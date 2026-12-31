import SwiftUI

/// Plays some music in the rooms chosen here, and can keep it as a favorite.
struct PlaySheet: View {
    @State private var favorite: Favorite
    @Environment(HouseStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var isSaved = false
    @State private var problem: String?

    /// - Parameter volumes: The rooms chosen at first.
    init(music: Music, volumes: [MediaPlayer.ID: Double]) {
        // An album is meant to be heard in order.
        let isPlaylist = SpotifyLink(music.uri)?.kind == "playlist"
        _favorite = State(initialValue: Favorite(name: music.title, music: music, volumes: volumes, isShuffled: isPlaylist))
    }

    var body: some View {
        NavigationStack {
            Form {
                heading
                RoomChoices(volumes: $favorite.volumes)
                Section { Toggle("Shuffle", isOn: $favorite.isShuffled) }.listRowBackground(Color.card)
                if store.shelf.canEdit { saving }
            }
            .contentMargins(.top, 8, for: .scrollContent)
            .scrollContentBackground(.hidden)
            .background(.backdrop)
            .navigationTitle("Play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Play", action: play).disabled(!hasRooms) }
            }
        }
    }

    private var heading: some View {
        HStack(spacing: 16) {
            AlbumArt(url: favorite.music.artwork).frame(width: 84)
            VStack(alignment: .leading, spacing: 4) {
                Text(favorite.music.title).font(.title2.weight(.semibold)).lineLimit(2)
                if let detail = favorite.music.detail { Text(detail).font(.footnote).foregroundStyle(.secondary) }
                if let page = favorite.music.spotifyPage { Link("Open Spotify", destination: page).font(.footnote) }
            }
        }
        .listRowBackground(Color.card)
    }

    private var saving: some View {
        Section {
            Button { Task { await save() } } label: {
                Label(isSaved ? "Saved" : "Save", systemImage: isSaved ? "star.fill" : "star")
            }
            .disabled(isSaved || favorite.volumes.isEmpty)
        } footer: {
            if let problem { Text(problem).foregroundStyle(.red) }
        }
        .listRowBackground(Color.card)
    }

    private var hasRooms: Bool {
        guard let house = store.house else { return false }
        return !house.speakers(for: favorite).isEmpty || house.receiver(for: favorite) != nil
    }

    private func play() {
        store.play(favorite)
        dismiss()
    }

    private func save() async {
        do {
            try await store.shelf.change { $0.save(favorite) }
            isSaved = true
        } catch {
            problem = "Couldn’t save it. \(error.localizedDescription)"
        }
    }
}

#Preview {
    PlaySheet(music: SpotifyLibrary.demo.playlists[2], volumes: ["gym.speaker": 0.3])
        .modifier(DemoPreview())
}
