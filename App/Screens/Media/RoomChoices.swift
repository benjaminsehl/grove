import SwiftUI

/// The rooms that music plays in, and how loud each one is.
struct RoomChoices: View {
    @Binding var volumes: [MediaPlayer.ID: Double]
    @Environment(HouseStore.self) private var store
    @Environment(SpotifyAccount.self) private var spotify

    var body: some View {
        Section("Plays in, and how loud") {
            ForEach(store.house?.speakers ?? []) { speaker in
                RoomChoice(speaker: speaker, volume: $volumes[speaker.id])
            }
        }
        .listRowBackground(Color.card)
        if let receiver = store.house?.theatre?.receiver { theatre(receiver) }
    }

    @ViewBuilder
    private func theatre(_ receiver: MediaPlayer) -> some View {
        let isChosen = volumes[receiver.id] != nil
        Section {
            RoomChoice(speaker: receiver, volume: $volumes[receiver.id])
        }
        .listRowBackground(Color.card)
        if isChosen, !spotify.mayPlay {
            Section { SpotifySignInCard().listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
        }
    }
}
