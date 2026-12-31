import SwiftUI

/// One space's favorites and a mix of playlists for its tastes. A tap plays there, as loud as the rooms are now.
struct SpaceMusic: View {
    let space: MusicSpace
    @Environment(HouseStore.self) private var store
    @Environment(SpotifyAccount.self) private var spotify
    /// Kept as favorites, so a tile can tell that it is starting or playing.
    @State private var found: [Favorite] = []
    @State private var problem: String?
    @State private var opened: Music?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal) { tiles.padding(.vertical, 5) }
                .fixedSize(horizontal: false, vertical: true)
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
            if let problem { Text(problem).font(.subheadline).foregroundStyle(.secondary) }
        }
        .sheet(item: $opened) { PlaySheet(music: $0, volumes: volumes) }
        .task(id: spotify.isSignedIn) { await search() }
    }

    private var tiles: some View {
        LazyHStack(alignment: .top, spacing: 14) {
            ForEach(favorites) { favorite in
                FavoriteTile(favorite: favorite) { store.play(favorite) }
            }
            ForEach(found.filter { !favorites.map(\.music.uri).contains($0.music.uri) }) { suggestion in
                FavoriteTile(favorite: suggestion, detail: suggestion.music.detail) { play(suggestion) }
                    .contextMenu { menu(for: suggestion) }
            }
        }
    }

    @ViewBuilder
    private func menu(for suggestion: Favorite) -> some View {
        Button("Choose rooms", systemImage: "hifispeaker.2") { opened = suggestion.music }
        if store.shelf.canEdit {
            Button("Keep in \(space.kind.name)", systemImage: "star") { Task { await keep(suggestion) } }
        }
        if let page = suggestion.music.spotifyPage { Link("Open Spotify", destination: page) }
    }

    private var favorites: [Favorite] {
        store.shelf.settings.favorites.filter { store.house?.space(of: $0) == space.kind }
    }

    private var volumes: [MediaPlayer.ID: Double] { store.house?.volumes(in: space.kind) ?? [:] }

    private func search() async {
        problem = nil
        guard spotify.isSignedIn else {
            found = []
            return
        }
        do {
            let playlists = try await spotify.playlists(for: space)
            guard !Task.isCancelled else { return }
            found = playlists.map { Favorite(name: $0.title, music: $0, volumes: volumes) }
            if found.isEmpty { problem = "Spotify found no playlists for \(space.kind.name)." }
        } catch {
            if !Task.isCancelled { problem = error.localizedDescription }
        }
    }

    /// The rooms may have been turned up or down since the playlist was found.
    private func withRooms(_ suggestion: Favorite) -> Favorite {
        var favorite = suggestion
        favorite.volumes = volumes
        return favorite
    }

    private func play(_ suggestion: Favorite) {
        store.play(withRooms(suggestion))
    }

    private func keep(_ suggestion: Favorite) async {
        do {
            try await store.shelf.change { $0.save(withRooms(suggestion)) }
        } catch {
            store.notice = "\(suggestion.name) couldn’t be saved"
        }
    }
}
