import SwiftUI

/// A playlist or album as its cover, with its title below.
struct MusicTile: View {
    let music: Music
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                AlbumArt(url: music.artwork)
                VStack(alignment: .leading, spacing: 2) {
                    Text(music.title).font(.subheadline.weight(.semibold))
                    if let detail = music.detail { Text(detail).font(.footnote).foregroundStyle(.secondary) }
                }
                .lineLimit(1)
            }
            .frame(width: FavoriteTile.width, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .contextMenu {
            if let page = music.spotifyPage { Link("Open Spotify", destination: page) }
        }
    }
}
