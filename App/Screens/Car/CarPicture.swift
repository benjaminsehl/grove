import SwiftUI

/// The car from above. Its trunk and frunk open, its cabin glows while the climate is on, and its plug while it charges.
struct CarPicture: View {
    static let height: CGFloat = 384
    private static let width = height / 2

    let car: Car
    let isFlashing: Bool

    var body: some View {
        ZStack {
            half(.frunk, at: .top)
            half(.trunk, at: .bottom)
            cabin
            light(.green, size: 30).position(x: Self.width * 0.19, y: Self.height * 0.865).opacity(car.charging == .charging ? 1 : 0)
            headlights
        }
        .frame(width: Self.width, height: Self.height)
        .animation(.smooth, value: car)
        .accessibilityHidden(true)
    }

    /// One picture has both open. Each half is either that or the shut one, because their shadows would add up.
    private func half(_ part: Car.Part, at edge: Alignment) -> some View {
        let isOpen = car.openParts.contains(part)
        return ZStack {
            Image("car-above").resizable().opacity(isOpen ? 0 : 1)
            Image("car-above-open").resizable().opacity(isOpen ? 1 : 0)
        }
        .mask(alignment: edge) { Rectangle().frame(height: Self.height / 2) }
    }

    private var cabin: some View {
        Capsule()
            .fill(.glow)
            .frame(width: Self.width * 0.46, height: Self.height * 0.38)
            .blur(radius: 18)
            .blendMode(.screen)
            .position(x: Self.width / 2, y: Self.height * 0.56)
            .opacity(car.isClimateOn == true ? 0.42 : 0)
    }

    private var headlights: some View {
        ZStack {
            light(.white, size: 80).position(x: Self.width * 0.27, y: Self.height * 0.135)
            light(.white, size: 80).position(x: Self.width * 0.73, y: Self.height * 0.135)
        }
        .opacity(isFlashing ? 1 : 0)
        .animation(isFlashing ? .easeInOut(duration: 0.3).repeatForever() : .smooth, value: isFlashing)
    }

    private func light(_ color: Color, size: CGFloat) -> some View {
        RadialGradient(colors: [color, color.opacity(0.3), .clear], center: .center, startRadius: 0, endRadius: size / 2)
            .frame(width: size, height: size)
            .blendMode(.plusLighter)
    }
}
