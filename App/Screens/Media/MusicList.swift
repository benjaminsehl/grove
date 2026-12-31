import SwiftUI

/// Some music under a title, or nothing at all when there is none.
struct MusicList: View {
    let title: String
    let items: [Music]
    let symbol: String
    let onTap: (Music) -> Void
    /// Nil when a favorite can't be made from here.
    let onFavorite: ((Music) -> Void)?

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(title).font(.headline).foregroundStyle(.secondary)
                rows.padding(.horizontal, 16).cardBackground()
            }
        }
    }

    private var rows: some View {
        LazyVStack(spacing: 0) {
            ForEach(items) { music in
                MusicRow(music: music, symbol: symbol) { onTap(music) }.contextMenu { menu(for: music) }
                if music.id != items.last?.id { Divider() }
            }
        }
    }

    @ViewBuilder
    private func menu(for music: Music) -> some View {
        if let page = music.spotifyPage { Link("Open Spotify", destination: page) }
        if let onFavorite { Button("Make it a favorite", systemImage: "star") { onFavorite(music) } }
    }
}
