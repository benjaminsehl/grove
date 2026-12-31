import SwiftUI

/// A favorite as its cover, with its name and rooms below. Tap it to play it there.
struct FavoriteTile: View {
    static let width = 116.0

    let favorite: Favorite
    /// Shown below the name instead of the rooms.
    var detail: String?
    let onPlay: () -> Void
    @Environment(HouseStore.self) private var store
    @State private var taps = 0

    var body: some View {
        let isPlaying = store.house?.leader(playing: favorite) != nil
        Button {
            taps += 1
            onPlay()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                AlbumArt(url: favorite.music.artwork)
                    .frame(width: Self.width)
                    .overlay {
                        // Around the cover, not on it.
                        if isPlaying { RoundedRectangle(cornerRadius: 12).stroke(.ember, lineWidth: 3).padding(-5) }
                    }
                VStack(alignment: .leading, spacing: 2) {
                    Text(favorite.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isPlaying ? AnyShapeStyle(.ember) : AnyShapeStyle(.primary))
                    Text(status).font(.footnote).foregroundStyle(.secondary)
                }
                .lineLimit(1)
            }
            .frame(width: Self.width, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(store.starting.favorite == favorite.id)
        .accessibilityAddTraits(isPlaying ? .isSelected : [])
        .sensoryFeedback(.impact, trigger: taps)
    }

    private var status: String {
        if store.starting.favorite == favorite.id { return "Starting…" }
        return detail ?? store.house?.roomNames(of: favorite) ?? ""
    }
}
