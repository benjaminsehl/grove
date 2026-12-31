import SwiftUI

/// A ring that fills with light as photos are taken.
struct ProgressRing: View {
    let progress: Double
    var width: CGFloat = 4

    var body: some View {
        ZStack {
            Circle().stroke(.wall.opacity(0.5), lineWidth: width)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(.ember, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if progress == 1 { Image(systemName: "checkmark").font(.caption2.weight(.bold)).foregroundStyle(.ember) }
        }
        .padding(width / 2)
        .animation(.smooth, value: progress)
        .accessibilityHidden(true)
    }
}
