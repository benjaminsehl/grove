import SwiftUI

/// The film to go on with and the apps for films, each one tap away on the screen of a room.
struct MoviesShelf: View {
    /// Brings up the remote. It also comes with an app, because there is a film to pick.
    let onOpen: (MediaPlayer) -> Void
    @AppStorage("movieScreen") private var chosen = ""
    @Environment(HouseStore.self) private var store

    var body: some View {
        let screens = store.house?.filmScreens ?? []
        if let screen = screens.first(where: { $0.id == chosen }) ?? screens.first {
            VStack(alignment: .leading, spacing: 4) {
                ShelfHeader(title: "Movies") {
                    ScreenMenu(screens: screens, screen: screen, scene: .movie, chosen: $chosen)
                }
                ScrollView(.horizontal) { tiles(on: screen).padding(.vertical, 6) }
                    .scrollIndicators(.hidden)
                    .scrollClipDisabled()
                    .disabled(store.status != .live || !store.answers(screen))
                    .opacity(store.answers(screen) ? 1 : 0.5)
            }
        }
    }

    private func tiles(on screen: MediaPlayer) -> some View {
        let open = store.house?.pictures.contains { $0.id == screen.id } == true ? store.app(on: screen) : nil
        return HStack(spacing: 14) {
            if let film = store.house?.pausedFilm, film.id == screen.id, let theatre = store.house?.theatre {
                PausedFilmTile(film: film) { store.start(.paused, in: theatre) }
            }
            ForEach(ScreenApp.films(on: screen)) { app in
                ShelfTile(name: app.name, isOn: open == app, size: CGSize(width: 132, height: 80)) {
                    // What is open stays as it is.
                    if open != app { store.open(app, on: screen) }
                    onOpen(screen)
                } picture: {
                    AppPlate(app: app)
                }
            }
        }
    }
}

/// The film that was left paused, and how far it got.
private struct PausedFilmTile: View {
    let film: MediaPlayer
    let onTap: () -> Void

    var body: some View {
        ShelfTile(name: "Resume \(film.pictureTitle)", isOn: false, size: CGSize(width: 142, height: 80), onTap: onTap) {
            ZStack {
                if let artwork = film.artwork {
                    AsyncImage(url: artwork) { $0.resizable().scaledToFill() } placeholder: { Color.card }
                } else {
                    Text(film.pictureTitle)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .padding(.top, 8)
                }
                Image(systemName: "play.fill")
                    .frame(width: 36, height: 36)
                    .foregroundStyle(.white)
                    .background(.black.opacity(0.6), in: .circle)
            }
            .frame(width: 142, height: 80)
            .overlay(alignment: .bottom) {
                if let progress = film.progress {
                    ProgressView(value: min(progress.elapsed(at: .now, isPlaying: false), progress.duration), total: progress.duration)
                        .tint(.white)
                        .padding(.horizontal, 10)
                        .padding(.bottom, 9)
                }
            }
        }
    }
}

extension HouseStore {
    /// Whether a screen can be started: a TV that answers, or a theatre whose receiver does.
    func answers(_ screen: MediaPlayer) -> Bool {
        screen.kind == .tv ? screen.state != .unreachable : house?.reachableReceiver != nil
    }
}

#Preview {
    MoviesShelf { _ in }.padding().modifier(DemoPreview())
}
