import SwiftUI

struct PlayButton: View {
    let player: MediaPlayer
    @Environment(HouseStore.self) private var store

    var body: some View {
        let isPlaying = player.state == .playing
        Button {
            store.set(.playing(!isPlaying), on: player)
        } label: {
            Label(isPlaying ? "Pause" : "Play", systemImage: isPlaying ? "pause.fill" : "play.fill")
                .labelStyle(.iconOnly)
                .font(.title2)
                .foregroundStyle(.backdrop)
                .frame(width: 56, height: 56)
                .background(.primary, in: .circle)
        }
        .buttonStyle(.plain)
        .contentTransition(.symbolEffect(.replace))
        .sensoryFeedback(.impact, trigger: isPlaying)
    }
}
