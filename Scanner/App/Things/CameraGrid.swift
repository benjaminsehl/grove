import SwiftUI

/// Thirds, to help hold the phone square to a painting or a wall.
struct CameraGrid: View {
    var body: some View {
        GeometryReader { proxy in
            Path { path in
                for third in [1.0 / 3, 2.0 / 3] {
                    path.move(to: CGPoint(x: proxy.size.width * third, y: 0))
                    path.addLine(to: CGPoint(x: proxy.size.width * third, y: proxy.size.height))
                    path.move(to: CGPoint(x: 0, y: proxy.size.height * third))
                    path.addLine(to: CGPoint(x: proxy.size.width, y: proxy.size.height * third))
                }
            }
            .stroke(.white.opacity(0.35), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
