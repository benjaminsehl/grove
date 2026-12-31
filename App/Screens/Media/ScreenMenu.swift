import SwiftUI

/// The room a shelf plays in, and the way to another one. In the theatre it also leads to what a scene turns on.
struct ScreenMenu: View {
    let screens: [MediaPlayer]
    let screen: MediaPlayer
    /// The theatre scene that the shelf starts.
    let scene: TheatreScene.Kind
    @Binding var chosen: MediaPlayer.ID
    @Environment(HouseStore.self) private var store
    @State private var edited: TheatreScene?

    var body: some View {
        Menu {
            Picker("Room", selection: Binding { screen.id } set: { chosen = $0 }) {
                ForEach(screens) { Text(room(of: $0)).tag($0.id) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
            // The house's own script decides for itself.
            if screen.kind != .tv, store.shelf.canEdit, scene != .movie || store.house?.movieScript == nil {
                Button("Edit", systemImage: "slider.horizontal.3") {
                    edited = store.theatreScenes.first { $0.kind == scene }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text(room(of: screen))
                Image(systemName: "chevron.down").font(.caption.weight(.bold))
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(.ember)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .sheet(item: $edited) { TheatreSceneEditor(scene: $0) }
    }

    private func room(of screen: MediaPlayer) -> String { store.house?.groupName(of: screen) ?? screen.name }
}
