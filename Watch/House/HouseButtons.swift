import SwiftUI

/// The parts of the app, along the bottom. The ones at the ends sit a little higher, because the screen is round there.
struct HouseButtons: View {
    let hasCameras: Bool
    let width: CGFloat
    let open: (WatchPage) -> Void

    private static let lift: CGFloat = 7

    var body: some View {
        HStack(spacing: 0) {
            button("Scenes", "sparkles", .scenes).offset(y: -Self.lift)
            if hasCameras { button("Cameras", "video.fill", .cameras) }
            button("Climate", "thermometer.medium", .climate)
            button("Media", "play.fill", .media).offset(y: -Self.lift)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 5)
    }

    private func button(_ name: String, _ symbol: String, _ page: WatchPage) -> some View {
        let size = min(width * 0.183, 40)
        return Button { open(page) } label: {
            Image(systemName: symbol)
                .font(.system(size: size * 0.45, weight: .semibold))
                .frame(width: size, height: size)
                .glassEffect(in: .circle)
                .frame(maxWidth: .infinity)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }
}
