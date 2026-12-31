import SwiftUI

/// What the main group of speakers plays, over its cover. The Crown sets how loud the whole group is.
struct MusicPage: View {
    @Environment(HouseStore.self) private var store

    var body: some View {
        if let house = store.house, let leader = house.leader(withMember: store.starting.speaker) {
            CrownValue(level: leader.volume ?? 0, step: 0.02, onChange: { store.setVolume(ofGroup: leader, to: $0) }) { volume in
                VStack(spacing: 8) {
                    song(leader)
                    buttons(leader)
                }
                .corners {
                    CornerLink(name: "Speakers", symbol: "hifispeaker.2.fill", page: .speakers)
                    loudness(of: leader, volume, in: house)
                    CornerLink(name: "Play something", symbol: "music.note.list", page: .play)
                }
            }
            .containerBackground(for: .navigation) { backdrop(leader) }
        } else {
            PlayPage()
        }
    }

    private func song(_ leader: MediaPlayer) -> some View {
        VStack(spacing: 0) {
            Text(leader.title ?? "Nothing playing").font(.headline)
            if let artist = leader.artist { Text(artist).font(.footnote).foregroundStyle(.secondary) }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    /// Where it plays and how loud, short enough to fit between the buttons.
    private func loudness(of leader: MediaPlayer, _ volume: Double, in house: House) -> some View {
        let others = house.group(of: leader).count - 1
        return VStack(spacing: 0) {
            Text(others > 0 ? "\(leader.name) +\(others)" : leader.name).foregroundStyle(.secondary)
            Text(volume.percent).fontWeight(.semibold)
        }
        .font(.caption2)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel("\(house.groupName(of: leader)), \(volume.percent)")
    }

    private func buttons(_ leader: MediaPlayer) -> some View {
        HStack(spacing: 10) {
            skipButton("Previous", "backward.fill") { store.skipBack(leader) }
            // Also answers a double tap of two fingers.
            PlayButton(player: leader).handGestureShortcut(.primaryAction)
            skipButton("Next", "forward.fill") { store.skipForward(leader) }
        }
        .disabled(!leader.hasSong)
    }

    private func skipButton(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.title3)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func backdrop(_ leader: MediaPlayer) -> some View {
        Color.black
            .overlay { Cover(url: leader.artwork) { Color.black }.blur(radius: 18).opacity(0.55) }
            .clipped()
    }
}

#Preview {
    NavigationStack { MusicPage() }.modifier(DemoPreview())
}
