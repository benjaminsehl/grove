import SwiftUI

/// The light on the floor around the car: warm while the climate is on, and cool otherwise.
struct CarGlow: View {
    let isWarm: Bool

    var body: some View {
        Rectangle()
            .fill(.backdrop)
            .overlay { EllipticalGradient(colors: [(isWarm ? Color.glow : .window).opacity(isWarm ? 0.2 : 0.14), .clear]) }
            .ignoresSafeArea()
            .animation(.smooth, value: isWarm)
    }
}
