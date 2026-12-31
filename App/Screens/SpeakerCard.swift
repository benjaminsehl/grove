import SwiftUI

/// The speaker in a room: what it plays, who it plays with, and its volume.
struct SpeakerCard: View {
    let speaker: MediaPlayer
    @Environment(HouseStore.self) private var store

    var body: some View {
        let isOffline = speaker.state == .unreachable
        VStack(spacing: 0) {
            DeviceRow(name: "Speaker", status: status) {
                // A group plays and pauses together, and its leader has the song.
                if leader.hasSong { PlayButton(player: leader).disabled(isOffline) }
            }
            if !isOffline, speaker.volume != nil {
                VolumeSlider(player: speaker).padding(.bottom, 12)
            }
        }
        .padding(.horizontal, 16)
        .opacity(isOffline ? 0.5 : 1)
        .cardBackground()
    }

    private var leader: MediaPlayer {
        store.house?.leaders.first { $0.id == speaker.leader } ?? speaker
    }

    private var status: String {
        guard speaker.state != .unreachable else { return "Offline" }
        let song = leader.title ?? "Nothing playing"
        let others = (store.house?.group(of: leader) ?? []).filter { $0.id != speaker.id }.map(\.name)
        return others.isEmpty ? song : "\(song), with \(others.formatted(.list(type: .and)))"
    }
}

#Preview {
    SpeakerCard(speaker: House.demo.speakers[0])
        .padding()
        .modifier(DemoPreview())
}
