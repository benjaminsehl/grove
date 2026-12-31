import SwiftUI

/// The title above the speakers, with a button that plays on all of them.
struct SpeakersHeader: View {
    let title: String
    let leader: MediaPlayer
    @Environment(HouseStore.self) private var store

    var body: some View {
        let isEverywhere = store.house?.reachableSpeakers.allSatisfy { $0.leader == leader.id } ?? true
        HStack {
            Text(title).font(.headline).foregroundStyle(.secondary)
            Spacer()
            Button("Everywhere") { store.playEverywhere(from: leader) }
                .buttonStyle(.bordered)
                .tint(.primary)
                .frame(minHeight: 44)
                .disabled(isEverywhere)
        }
    }
}
