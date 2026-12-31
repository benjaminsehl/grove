import SwiftUI

/// The favorites, and the ways to use the theatre.
struct PlayPage: View {
    @Environment(HouseStore.self) private var store

    var body: some View {
        let favorites = store.shelf.settings.favorites, theatre = store.house?.theatre
        List {
            if !favorites.isEmpty { Section("Favorites") { ForEach(favorites) { FavoriteRow(favorite: $0) } } }
            if let theatre { TheatreSection(theatre: theatre) }
        }
        .navigationTitle("Play")
        .overlay {
            if favorites.isEmpty, theatre == nil {
                ContentUnavailableView("No favorites", systemImage: "music.note", description: Text("Add them in Grove on your iPhone."))
            }
        }
        .task(id: store.status) { if store.status == .live { await store.shelf.load() } }
    }
}

/// A favorite with its rooms. A tap plays it there.
private struct FavoriteRow: View {
    let favorite: Favorite
    @Environment(HouseStore.self) private var store

    var body: some View {
        let isPlaying = store.house?.leader(playing: favorite) != nil
        let isStarting = store.starting.favorite == favorite.id
        Button { store.play(favorite) } label: {
            HStack(spacing: 10) {
                Cover(url: favorite.music.artwork) {
                    Color.raisedCard.overlay { Image(systemName: "music.note").foregroundStyle(.secondary) }
                }
                .frame(width: 38, height: 38)
                .clipShape(.rect(cornerRadius: 4))
                VStack(alignment: .leading, spacing: 0) {
                    Text(favorite.name)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(isPlaying ? AnyShapeStyle(.glow) : AnyShapeStyle(.primary))
                    Text(isStarting ? "Starting…" : store.house?.roomNames(of: favorite) ?? "")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
            }
        }
        .disabled(isStarting)
        .sensoryFeedback(.impact, trigger: isStarting)
    }
}

/// Movie, Xbox and Music in the theatre, and the way to turn it off.
private struct TheatreSection: View {
    let theatre: Theatre
    @Environment(HouseStore.self) private var store

    var body: some View {
        Section("Theatre") {
            ForEach(store.theatreScenes, content: button)
            if theatre.isOn || store.starting.scene != nil {
                Button("Turn off", systemImage: "power") { store.stop(theatre) }
            }
        }
        .disabled(store.status != .live || theatre.receiver.state == .unreachable)
    }

    private func button(_ scene: TheatreScene) -> some View {
        let isOn = store.currentTheatreScene == scene.kind
        return Button { store.start(scene, in: theatre) } label: {
            Label(store.starting.scene == scene.kind ? "Starting…" : scene.kind.name, systemImage: scene.kind.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(isOn ? AnyShapeStyle(.glow) : AnyShapeStyle(.primary))
        }
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .sensoryFeedback(.impact, trigger: isOn)
    }
}

#Preview {
    NavigationStack { PlayPage() }.modifier(DemoPreview())
}
