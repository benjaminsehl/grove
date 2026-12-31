import SwiftUI

/// Music for a part of the house: the family's favorites there, then playlists that fit what they like to hear in it.
struct SpacesSection: View {
    @Environment(HouseStore.self) private var store
    @State private var chosen: MusicSpace.Kind?
    @State private var edited: MusicSpace?

    var body: some View {
        if let kind = chosen ?? store.house?.musicSpaces.first {
            let space = store.shelf.settings.space(kind)
            VStack(alignment: .leading, spacing: 12) {
                header(space)
                ChoiceChips(choices: store.house?.musicSpaces ?? [], chosen: kind) { chosen = $0 } name: { $0.name }
                // A new space or new tastes start over.
                SpaceMusic(space: space).id(space.kind.rawValue + space.tastes.joined())
            }
            .sheet(item: $edited) { SpaceEditor(space: $0) }
        }
    }

    private func header(_ space: MusicSpace) -> some View {
        HStack(spacing: 14) {
            Text("Music for each space").font(.headline).foregroundStyle(.secondary)
            Spacer()
            if store.shelf.canEdit {
                Button { edited = space } label: {
                    Label("Change what \(space.kind.name) plays", systemImage: "slider.horizontal.3")
                        .labelStyle(.iconOnly)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
            }
        }
    }
}
