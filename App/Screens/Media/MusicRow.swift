import SwiftUI

/// A playlist, album or song with its cover. A tap anywhere on it does what its button shows.
struct MusicRow: View {
    let music: Music
    let symbol: String
    let onTap: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            onTap()
        } label: {
            HStack(spacing: 12) {
                AlbumArt(url: music.artwork).frame(width: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(music.title).font(.body.weight(.semibold))
                    if let detail = music.detail { Text(detail).font(.footnote).foregroundStyle(.secondary) }
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: symbol)
                    .frame(width: 44, height: 44)
                    .background(.button, in: .circle)
            }
            .frame(minHeight: 72)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact, trigger: taps)
    }
}
