import SwiftUI

/// Keeps what is playing as a favorite, with its rooms and how loud they are. The star is full when it is one already,
/// and then opens it.
struct SavePlayingButton: View {
    let leader: MediaPlayer
    @Environment(HouseStore.self) private var store
    @Environment(SpotifyAccount.self) private var spotify
    @State private var edited: Favorite?
    @State private var isSaving = false

    var body: some View {
        let saved = store.shelf.settings.favorites.first { store.house?.leader(playing: $0)?.id == leader.id }
        Button {
            if let saved { edited = saved } else { Task { await save() } }
        } label: {
            Label(saved == nil ? "Save as a favorite" : "Edit favorite", systemImage: saved == nil ? "star" : "star.fill")
                .labelStyle(.iconOnly)
                .font(.title2)
                .foregroundStyle(saved == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(.ember))
                .frame(width: 44, height: 56)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(isSaving)
        .sensoryFeedback(.success, trigger: saved?.id) { $1 != nil }
        .sheet(item: $edited) { FavoriteEditor(favorite: $0) }
    }

    /// A playlist is saved right away. Anything else is a guess, such as the album of a song, so it is shown first.
    private func save() async {
        isSaving = true
        defer { isSaving = false }
        let known = store.starting.music + store.shelf.settings.favorites.map(\.music)
        let volumes = store.house?.volumes(inGroupOf: leader) ?? [:]
        guard let music = await spotify.source(of: leader, known: known) else {
            store.notice = "The speaker doesn’t say which playlist this is"
            return
        }
        let favorite = Favorite(name: music.title, music: music, volumes: volumes)
        guard SpotifyLink(music.uri)?.kind == "playlist" else {
            edited = favorite
            return
        }
        do {
            try await store.shelf.change { $0.save(favorite) }
        } catch {
            store.notice = "\(music.title) couldn’t be saved"
        }
    }
}
