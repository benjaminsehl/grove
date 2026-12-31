import SwiftUI

/// A song that was left paused, small because nothing plays. A tap brings up the rest of it.
struct PausedSong: View {
    let leader: MediaPlayer
    let onOpen: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Button(action: onOpen) { song }.buttonStyle(.plain)
            PlayButton(player: leader)
        }
    }

    private var song: some View {
        HStack(spacing: 14) {
            AlbumArt(url: leader.artwork).frame(width: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(leader.title ?? "").font(.headline)
                if let artist = leader.artist { Text(artist).font(.subheadline).foregroundStyle(.secondary) }
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
    }
}

#Preview {
    PausedSong(leader: House.demo.speakers[0]) {}
        .padding()
        .modifier(DemoPreview())
}
