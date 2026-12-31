import Foundation
import Observation

/// The person's own Spotify: signing in, their music, and search. The speakers play the music through
/// Home Assistant, and only the theatre's receiver through Spotify itself.
@MainActor
@Observable
final class SpotifyAccount {
    private(set) var library = SpotifyLibrary()
    /// The library is kept for a while, because Spotify limits how often an app may ask.
    private var libraryExpires = Date.distantPast
    /// What was found for each space, kept while the app runs for the same reason.
    private var suggestions: [String: [Music]] = [:]
    let connection = SpotifyConnection()
    let isDemo: Bool

    /// - Parameter demo: Made-up music to show without signing in.
    init(demo: SpotifyLibrary? = nil) {
        isDemo = demo != nil
        library = demo ?? library
    }

    var isSignedIn: Bool { isDemo || connection.tokens != nil }

    /// Whether the sign-in is from before the app showed recent music and albums, which need more permissions.
    var needsMoreAccess: Bool { connection.tokens?.covers(SpotifyApp.libraryScopes) == false }

    /// Whether the sign-in lets the app play in the theatre.
    var mayPlay: Bool { isDemo || connection.tokens?.covers(SpotifyApp.playbackScopes) == true }

    func finish(_ signIn: SpotifySignIn, with callback: URL) async throws {
        try await connection.finish(signIn, with: callback)
        libraryExpires = .distantPast
    }

    func signOut() {
        connection.signOut()
        library = SpotifyLibrary()
        suggestions = [:]
        libraryExpires = .distantPast
    }

    /// Loads each part by itself, so one that fails doesn't take the others along.
    /// - Parameter again: Asks Spotify even when the library is recent.
    func loadLibrary(again: Bool = false) async throws {
        guard !isDemo, again || libraryExpires < .now else { return }
        // Recent music comes last, because it is named by the playlists.
        let parts = needsMoreAccess ? [loadPlaylists] : [loadPlaylists, loadAlbums, loadRecent]
        var problem: (any Error)?
        for load in parts {
            do {
                try await load()
            } catch {
                problem = problem ?? error
            }
        }
        if let problem { throw problem }
        libraryExpires = .now + 600
    }

    func search(_ text: String) async throws -> SpotifyResults {
        if isDemo { return library.search(text) }
        let reply: SpotifyReply.Search = try await connection.fetch(
            "search", ["q": text, "type": "playlist,album,track", "limit": "8"]
        )
        return reply.results
    }

    /// Playlists for all of a space's tastes, mixed. When Spotify fails partway, it shows what was found until then.
    func playlists(for space: MusicSpace) async throws -> [Music] {
        var found: [(taste: String, playlists: [Music])] = []
        for taste in space.tastes {
            do {
                found.append((taste, try await playlists(for: taste)))
            } catch {
                if found.isEmpty { throw error }
                break
            }
        }
        return MusicSpace.mix(found)
    }

    /// Playlists that fit some words, such as "workout". Spotify doesn't recommend music to a personal app.
    private func playlists(for taste: String) async throws -> [Music] {
        if isDemo { return library.playlists }
        if let found = suggestions[taste] { return found }
        let reply: SpotifyReply.Search = try await connection.fetch(
            "search", ["q": taste, "type": "playlist", "limit": "10"]
        )
        suggestions[taste] = reply.results.playlists
        return reply.results.playlists
    }

    /// The playlist or album that a speaker is playing from, so it can be started again. A speaker only gives the
    /// playlist's title and the song.
    /// - Parameter known: Music the app has met outside this library.
    func source(of player: MediaPlayer, known: [Music]) async -> Music? {
        if let title = player.playlist, let music = (known + library.all).first(where: { $0.title == title }) { return music }
        if let music = await sourceOnSpotify(of: player) { return music }
        guard let song = player.spotifySong else { return nil }
        let track: SpotifyReply.Track? = try? await connection.fetch("tracks/\(song.id)")
        if let album = track?.album { return album.music }
        return try? await song.music()
    }

    /// Spotify knows what its own app started, but it could be playing something else than this speaker.
    private func sourceOnSpotify(of player: MediaPlayer) async -> Music? {
        guard isSignedIn, !needsMoreAccess, let title = player.title,
              let playing: SpotifyReply.Playing = try? await connection.fetch("me/player/currently-playing"),
              playing.item?.name == title, let link = playing.context.flatMap({ SpotifyLink($0.uri) })
        else { return nil }
        return try? await link.music()
    }

    private func loadPlaylists() async throws {
        var page: SpotifyReply.Page<SpotifyReply.Playlist> = try await connection.fetch("me/playlists", ["limit": "50"])
        var found = page.items.compactMap { $0?.music }
        while let next = page.next {
            page = try await connection.fetch(next)
            found += page.items.compactMap { $0?.music }
        }
        library.playlists = found
    }

    private func loadAlbums() async throws {
        let page: SpotifyReply.Page<SpotifyReply.SavedAlbum> = try await connection.fetch(
            "me/albums", ["limit": "\(SpotifyLibrary.shelfLength)"]
        )
        library.albums = page.items.compactMap { $0?.album.music }
    }

    private func loadRecent() async throws {
        let page: SpotifyReply.Page<SpotifyReply.Played> = try await connection.fetch(
            "me/player/recently-played", ["limit": "50"]
        )
        library.recent = SpotifyLibrary.recent(page.items.compactMap { $0 }, playlists: library.playlists)
    }
}
