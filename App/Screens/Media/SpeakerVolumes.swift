import SwiftUI

/// Every speaker with its volume, and whether it plays along with the group on show.
struct SpeakerVolumes: View {
    let leader: MediaPlayer
    /// A speaker in the group on show. It changes when that speaker leaves the group.
    @Binding var member: MediaPlayer.ID?
    @Environment(HouseStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SpeakersHeader(title: "Playing in", leader: leader)
            PlayerList(players: store.house?.speakers ?? []) { speaker in
                SpeakerRow(speaker: speaker, isPlayingHere: speaker.leader == leader.id) {
                    member = store.toggle(speaker, inGroupOf: leader)
                }
            }
            if let receiver = store.house?.reachableReceiver { TheatreSpeaker(receiver: receiver, leader: leader) }
        }
    }
}
