import SwiftUI

/// Every speaker, and whether it plays along. Its name opens its own volume.
struct SpeakersPage: View {
    @Environment(HouseStore.self) private var store
    /// A speaker in the group on show. It changes when that speaker leaves the group.
    @State private var member: MediaPlayer.ID?

    var body: some View {
        if let house = store.house, let leader = house.leader(withMember: member ?? store.starting.speaker) {
            List {
                ForEach(house.reachableSpeakers) { row($0, leader) }
                Button("Play everywhere") { store.playEverywhere(from: leader) }
                    .disabled(house.reachableSpeakers.allSatisfy { $0.leader == leader.id })
            }
            .navigationTitle("Speakers")
        }
    }

    private func row(_ speaker: MediaPlayer, _ leader: MediaPlayer) -> some View {
        let isPlayingHere = speaker.leader == leader.id
        return SwitchRow(
            name: speaker.name, status: speaker.volume?.percent ?? "", symbol: isPlayingHere ? "checkmark" : "plus",
            isOn: isPlayingHere, page: speaker.volume == nil ? nil : .speaker(speaker.id)
        ) {
            member = store.toggle(speaker, inGroupOf: leader)
        }
    }
}

#Preview {
    NavigationStack { SpeakersPage() }.modifier(DemoPreview())
}
