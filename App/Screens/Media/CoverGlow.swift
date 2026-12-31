import SwiftUI

/// The light of a cover behind the top of the page, fading into the page. Without a cover it is a soft gray.
struct CoverGlow: View {
    let colors: [Color]?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Rectangle()
            .fill(.backdrop)
            .overlay(alignment: .top) {
                MeshGradient(
                    width: 3, height: 3,
                    points: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.5, 0.5], [1, 0.5], [0, 1], [0.5, 1], [1, 1]],
                    colors: colors ?? Array(repeating: .wall, count: 9)
                )
                .frame(height: 680)
                .mask { LinearGradient(colors: [.black, .black.opacity(0.7), .clear], startPoint: .top, endPoint: .bottom) }
                .opacity(colors == nil ? 0.25 : colorScheme == .dark ? 0.8 : 0.4)
            }
            .animation(.easeInOut(duration: 0.8), value: colors)
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

#Preview {
    CoverGlow(colors: [.red, .orange, .yellow, .purple, .red, .orange, .indigo, .purple, .black])
}
