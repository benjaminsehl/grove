import SwiftUI

/// The games on the Xbox, one tap each. A TV without a console plays them from the cloud, so there it is only the app.
struct GamesShelf: View {
    let onOpen: (MediaPlayer) -> Void
    @AppStorage("gameScreen") private var chosen = ""
    @Environment(HouseStore.self) private var store

    var body: some View {
        let screens = store.house?.gameScreens ?? []
        if let screen = screens.first(where: { $0.id == chosen }) ?? screens.first {
            VStack(alignment: .leading, spacing: 4) {
                ShelfHeader(title: "Games") {
                    ScreenMenu(screens: screens, screen: screen, scene: .xbox, chosen: $chosen)
                }
                ScrollView(.horizontal) { tiles(on: screen).padding(.vertical, 6) }
                    .scrollIndicators(.hidden)
                    // Lazy tiles would take all the height there is beside what is playing.
                    .fixedSize(horizontal: false, vertical: true)
                    .scrollClipDisabled()
                    .disabled(store.status != .live || !store.answers(screen))
                    .opacity(store.answers(screen) ? 1 : 0.5)
            }
        }
    }

    @ViewBuilder
    private func tiles(on screen: MediaPlayer) -> some View {
        let isOn = store.house?.pictures.contains { $0.id == screen.id } == true
        if screen.kind == .tv {
            cloud(on: screen, isOpen: isOn && store.app(on: screen) == .xbox)
        } else {
            LazyHStack(alignment: .top, spacing: 14) {
                ForEach(store.shelf.games) { tile(for: $0, isPlaying: isOn && screen.title == $0.name) }
            }
        }
    }

    private func cloud(on tv: MediaPlayer, isOpen: Bool) -> some View {
        ShelfTile(name: ScreenApp.xbox.name, isOn: isOpen, size: CGSize(width: 132, height: 80)) {
            if !isOpen { store.open(.xbox, on: tv) }
            onOpen(tv)
        } picture: {
            AppPlate(app: .xbox)
        }
    }

    private func tile(for game: Game, isPlaying: Bool) -> some View {
        GameTile(game: game, isOn: isPlaying) {
            guard !isPlaying, let theatre = store.house?.theatre else { return }
            store.start(.game(game), in: theatre)
        }
    }
}

/// A game as its box, with its name below.
private struct GameTile: View {
    let game: Game
    let isOn: Bool
    let onTap: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ShelfTile(name: game.name, isOn: isOn, size: CGSize(width: 104, height: 139), onTap: onTap) {
                AsyncImage(url: game.cover) { $0.resizable().scaledToFill() } placeholder: {
                    Image(systemName: "gamecontroller.fill").font(.title).foregroundStyle(.secondary)
                }
            }
            Text(game.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isOn ? AnyShapeStyle(.ember) : AnyShapeStyle(.primary))
                .lineLimit(1)
                .frame(width: 104, alignment: .leading)
                .accessibilityHidden(true)
        }
    }
}

#Preview {
    GamesShelf { _ in }.padding().modifier(DemoPreview())
}
