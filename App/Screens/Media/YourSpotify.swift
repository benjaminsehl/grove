import SwiftUI

/// The person's own music on the Media page, ready to play in any room, or the way to sign in.
struct YourSpotify: View {
    /// The group on show, whose rooms are chosen at first.
    let leader: MediaPlayer?
    @Environment(HouseStore.self) private var store
    @Environment(SpotifyAccount.self) private var spotify
    @State private var chosen: Music?
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let problem { Text(problem).font(.subheadline).foregroundStyle(.secondary) }
            if !spotify.isSignedIn || spotify.needsMoreAccess { SpotifySignInCard() }
            MusicShelf(title: "Recently played", items: spotify.library.recent) { chosen = $0 }
            MusicShelf(title: "Your playlists", items: spotify.library.playlists) { chosen = $0 }
            MusicShelf(title: "Your albums", items: spotify.library.albums) { chosen = $0 }
        }
        .sheet(item: $chosen) { music in
            PlaySheet(music: music, volumes: leader.flatMap { store.house?.volumes(inGroupOf: $0) } ?? [:])
        }
        .task(id: spotify.isSignedIn && !spotify.needsMoreAccess) { await load() }
    }

    private func load() async {
        guard spotify.isSignedIn else { return }
        problem = nil
        do {
            try await spotify.loadLibrary()
        } catch {
            if !Task.isCancelled { problem = error.localizedDescription }
        }
    }
}
