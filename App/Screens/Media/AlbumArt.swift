import SwiftUI

/// The cover of a song or a playlist, or a music note while there is none.
struct AlbumArt: View {
    let url: URL?
    /// Nil for small ones, which suit the lists.
    var corners: CGFloat?
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        Color.wall.opacity(0.4)
            .overlay {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Image(systemName: "music.note").font(.title2).foregroundStyle(.secondary)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .clipShape(.rect(cornerRadius: corners ?? (width == .compact ? 4 : 8)))
            .accessibilityHidden(true)
    }
}
