import SwiftUI

/// The family's favorites, side by side, and the way to a new one.
struct FavoritesRow: View {
    /// The group on show, whose rooms a new favorite starts with.
    let leader: MediaPlayer?
    /// Brings up the speakers, when nothing else on the page does.
    let onRooms: (() -> Void)?
    @Environment(HouseStore.self) private var store
    @Environment(SpotifyAccount.self) private var spotify
    @State private var edited: Favorite?
    @State private var isChoosingMusic = false
    @State private var chosen: Music?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            header
            ScrollView(.horizontal) { tiles.padding(.vertical, 4) }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
        }
        .sheet(isPresented: $isChoosingMusic, onDismiss: startEditing) {
            NavigationStack {
                SpotifyView { music in
                    chosen = music
                    isChoosingMusic = false
                }
            }
        }
        .sheet(item: $edited) { FavoriteEditor(favorite: $0) }
    }

    private var header: some View {
        ShelfHeader(title: "Music") {
            HStack(spacing: 8) {
                if let onRooms {
                    Button(action: onRooms) { symbol("Speakers", "hifispeaker.fill") }
                }
                if spotify.isSignedIn {
                    NavigationLink(value: HomePage.spotify) { symbol("Search", "magnifyingglass") }
                }
            }
            .foregroundStyle(.ember)
        }
    }

    private func symbol(_ name: LocalizedStringKey, _ symbol: String) -> some View {
        Label(name, systemImage: symbol)
            .labelStyle(.iconOnly)
            .font(.body.weight(.semibold))
            .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
            .contentShape(.rect)
    }

    private var tiles: some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(store.shelf.settings.favorites) { favorite in
                FavoriteTile(favorite: favorite) { store.play(favorite) }
                    .contextMenu { menu(for: favorite) }
            }
            if store.shelf.canEdit { addTile }
        }
    }

    /// The editor opens once the picker is gone, because two sheets can't share the screen.
    private func startEditing() {
        guard let music = chosen else { return }
        chosen = nil
        let volumes = leader.flatMap { store.house?.volumes(inGroupOf: $0) } ?? [:]
        edited = Favorite(name: music.title, music: music, volumes: volumes)
    }

    @ViewBuilder
    private func menu(for favorite: Favorite) -> some View {
        if let page = favorite.music.spotifyPage { Link("Open Spotify", destination: page) }
        if store.shelf.canEdit {
            Button("Edit", systemImage: "slider.horizontal.3") { edited = favorite }
            Button("Remove", systemImage: "trash", role: .destructive) {
                remove(favorite)
            }
        }
    }

    private func remove(_ favorite: Favorite) {
        Task { try? await store.shelf.change { $0.favorites.removeAll { $0.id == favorite.id } } }
    }

    private var addTile: some View {
        Button { isChoosingMusic = true } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: "plus")
                    .font(.title)
                    .foregroundStyle(.ember)
                    .frame(width: FavoriteTile.width, height: FavoriteTile.width)
                    .background(.card, in: .rect(cornerRadius: 8))
                Text("New favorite").font(.subheadline.weight(.semibold))
            }
        }
        .buttonStyle(.plain)
    }
}
