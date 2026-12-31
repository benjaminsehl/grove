/// The person's own music on Spotify.
struct SpotifyLibrary: Equatable, Sendable {
    /// Spotify asks for no more than this in one row.
    static let shelfLength = 20

    var recent: [Music] = []
    var playlists: [Music] = []
    var albums: [Music] = []

    var all: [Music] { playlists + albums + recent }

    /// Spotify lists the songs that were played. This is where they came from: one of the person's playlists, or else
    /// the song's album, because Spotify doesn't name other playlists.
    static func recent(_ played: [SpotifyReply.Played], playlists: [Music]) -> [Music] {
        var seen: Set<String> = []
        let sources = played.compactMap { song in
            playlists.first { $0.uri == song.context?.uri } ?? song.track.album?.music
        }
        return Array(sources.filter { seen.insert($0.uri).inserted }.prefix(shelfLength))
    }

    /// Finds music by its title, for the demo.
    func search(_ text: String) -> SpotifyResults {
        SpotifyResults(
            playlists: playlists.filter { $0.title.localizedCaseInsensitiveContains(text) },
            albums: albums.filter { $0.title.localizedCaseInsensitiveContains(text) }
        )
    }
}
