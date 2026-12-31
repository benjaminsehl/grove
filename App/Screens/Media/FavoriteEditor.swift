import SwiftUI

/// Names a favorite and chooses its rooms, how loud each one is, and whether it is shuffled.
struct FavoriteEditor: View {
    @State private var favorite: Favorite
    @Environment(HouseStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var problem: String?

    init(favorite: Favorite) {
        _favorite = State(initialValue: favorite)
    }

    var body: some View {
        NavigationStack {
            Form {
                music
                RoomChoices(volumes: $favorite.volumes)
                Section {
                    Toggle("Shuffle", isOn: $favorite.isShuffled)
                } footer: {
                    if let problem { Text(problem).foregroundStyle(.red) }
                }
                .listRowBackground(Color.card)
            }
            .contentMargins(.top, 8, for: .scrollContent)
            .scrollContentBackground(.hidden)
            .background(.backdrop)
            .navigationTitle("Favorite")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SaveButtons(canSave: !favorite.volumes.isEmpty && !favorite.name.isEmpty) { await save() }
            }
        }
    }

    private var music: some View {
        Section {
            HStack(spacing: 16) {
                AlbumArt(url: favorite.music.artwork).frame(width: 84)
                VStack(alignment: .leading, spacing: 4) {
                    TextField("Name", text: $favorite.name).font(.title2.weight(.semibold))
                    Text("\(favorite.music.title), on Spotify").font(.footnote).foregroundStyle(.secondary)
                }
            }
            NavigationLink("Change music") { SpotifyPicker { favorite.music = $0 } }
        }
        .listRowBackground(Color.card)
    }

    private func save() async {
        do {
            try await store.shelf.change { $0.save(favorite) }
            dismiss()
        } catch {
            problem = "Couldn’t save it. \(error.localizedDescription)"
        }
    }
}

/// Spotify, going back once something is chosen.
private struct SpotifyPicker: View {
    let onChoose: (Music) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SpotifyView { music in
            onChoose(music)
            dismiss()
        }
    }
}

#Preview {
    FavoriteEditor(favorite: MediaSettings.demo.favorites[0])
        .modifier(DemoPreview())
}
