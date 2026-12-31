import SwiftUI

/// The person's Spotify: their own music, search, and a place for a shared link. Tapping music asks where to play it, or
/// hands it over when another screen asked for some.
struct SpotifyView: View {
    var onChoose: ((Music) -> Void)?
    @Environment(HouseStore.self) private var store
    @Environment(SpotifyAccount.self) private var spotify
    @State private var text = ""
    @State private var results = SpotifyResults()
    @State private var problem: String?
    @State private var isSearching = false
    @State private var played: Music?
    @State private var newFavorite: Favorite?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) { content }.padding()
        }
        .scrollDismissesKeyboard(.immediately)
        .refreshable {
            if spotify.isSignedIn { await attempt { try await spotify.loadLibrary(again: true) } }
        }
        .frame(maxWidth: .infinity)
        .background(.backdrop)
        .overlay { if foundNothing { ContentUnavailableView.search(text: text) } }
        .navigationTitle(onChoose == nil ? "Spotify" : "Choose music")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { if spotify.isSignedIn, onChoose == nil { account } }
        .modifier(SearchField(text: $text, isShown: spotify.isSignedIn))
        .sheet(item: $played) { PlaySheet(music: $0, volumes: volumes) }
        .sheet(item: $newFavorite) { FavoriteEditor(favorite: $0) }
        .task(id: spotify.isSignedIn && !spotify.needsMoreAccess) {
            if spotify.isSignedIn { await attempt { try await spotify.loadLibrary() } }
        }
        .task(id: text) { await search() }
    }

    @ViewBuilder
    private var content: some View {
        if let problem { Text(problem).font(.subheadline).foregroundStyle(.secondary) }
        if !spotify.isSignedIn || spotify.needsMoreAccess { SpotifySignInCard() }
        if isBlank {
            MusicShelf(title: "Recently played", items: spotify.library.recent, onTap: use)
            MusicShelf(title: "Your albums", items: spotify.library.albums, onTap: use)
            list("Your playlists", spotify.library.playlists)
            PasteLinkCard(onMusic: use)
        } else {
            list("Playlists", results.playlists)
            list("Albums", results.albums)
            list("Songs", results.songs)
        }
    }

    private var account: some View {
        Menu("Account", systemImage: "ellipsis") {
            Button("Sign out of Spotify", role: .destructive, action: spotify.signOut)
        }
    }

    private func list(_ title: String, _ items: [Music]) -> some View {
        MusicList(
            title: title, items: items, symbol: onChoose == nil ? "play.fill" : "plus", onTap: use, onFavorite: onFavorite
        )
    }

    private var onFavorite: ((Music) -> Void)? {
        guard onChoose == nil, store.shelf.canEdit else { return nil }
        return makeFavorite
    }

    private func use(_ music: Music) {
        if let onChoose {
            onChoose(music)
        } else {
            played = music
        }
    }

    private func makeFavorite(_ music: Music) {
        newFavorite = Favorite(name: music.title, music: music, volumes: volumes)
    }

    /// Waits for a pause in the typing, so not every letter is a search.
    private func search() async {
        guard !isBlank else {
            results = SpotifyResults()
            return
        }
        isSearching = true
        defer { isSearching = false }
        guard (try? await Task.sleep(for: .milliseconds(500))) != nil else { return }
        await attempt { results = try await spotify.search(text) }
    }

    private func attempt(_ work: () async throws -> Void) async {
        problem = nil
        do {
            try await work()
        } catch {
            if !Task.isCancelled { problem = error.localizedDescription }
        }
    }

    private var foundNothing: Bool {
        spotify.isSignedIn && !isBlank && !isSearching && results.isEmpty && problem == nil
    }

    private var isBlank: Bool { text.allSatisfy(\.isWhitespace) }

    /// The rooms that are on, to start from.
    private var volumes: [MediaPlayer.ID: Double] {
        guard let house = store.house, let leader = house.leader(withMember: store.starting.speaker) else { return [:] }
        return house.volumes(inGroupOf: leader)
    }
}

/// Search only works after signing in, so its field stays away until then.
private struct SearchField: ViewModifier {
    @Binding var text: String
    let isShown: Bool

    func body(content: Content) -> some View {
        if isShown {
            content
                .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always), prompt: "Playlists, albums and songs")
                .autocorrectionDisabled()
        } else {
            content
        }
    }
}

#Preview {
    NavigationStack { SpotifyView() }
        .modifier(DemoPreview())
}
