import SwiftUI

/// Some music as covers in a row, or nothing at all when there is none.
struct MusicShelf: View {
    let title: String
    let items: [Music]
    let onTap: (Music) -> Void

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(title).font(.headline).foregroundStyle(.secondary)
                ScrollView(.horizontal) { tiles }
                    .fixedSize(horizontal: false, vertical: true)
                    .scrollIndicators(.hidden)
                    .scrollClipDisabled()
            }
        }
    }

    private var tiles: some View {
        LazyHStack(alignment: .top, spacing: 14) {
            ForEach(items.prefix(SpotifyLibrary.shelfLength)) { music in
                MusicTile(music: music) { onTap(music) }
            }
        }
    }
}
