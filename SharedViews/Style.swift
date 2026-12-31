import SwiftUI

/// The colors of the app. By day they are light, and from dusk they are dark.
extension ShapeStyle where Self == Color {
    /// The warm light of a lamp that is on. Black reads well on it.
    static var glow: Color { Color(day: [0.98, 0.73, 0.34], night: [0.95, 0.71, 0.37]) }
    /// The same light for words, signs and lines, which have to stand out from the page.
    static var ember: Color { Color(day: [0.70, 0.38, 0.03], night: [0.95, 0.71, 0.37]) }
    static var backdrop: Color { Color(day: [0.92, 0.935, 0.95], night: [0.06, 0.07, 0.08]) }
    static var card: Color { Color(day: [0.995, 0.995, 1], night: [0.11, 0.13, 0.14]) }
    /// A card on top of the drawer.
    static var raisedCard: Color { Color(day: [1, 1, 1], night: [0.16, 0.19, 0.20]) }
    static var drawer: Color { Color(day: [0.935, 0.95, 0.96], night: [0.11, 0.13, 0.14]) }
    /// Something that can be pressed, on a card or a page.
    static var button: Color { Color.primary.opacity(0.1) }
    /// Behind words that lie on a picture of the house.
    static var label: Color { Color(day: [1, 1, 1], night: [0, 0, 0]).opacity(0.6) }
    static var wall: Color { Color(day: [0.70, 0.73, 0.75], night: [0.36, 0.39, 0.41]) }
    static var window: Color { Color(day: [0.36, 0.52, 0.64], night: [0.56, 0.67, 0.75]) }
}

private extension Color {
    /// Each as red, green and blue. A Watch is always dark.
    init(day: SIMD3<Double>, night: SIMD3<Double>) {
        #if os(watchOS)
        self.init(red: night.x, green: night.y, blue: night.z)
        #else
        self.init(uiColor: UIColor { traits in
            let color = traits.userInterfaceStyle == .light ? day : night
            return UIColor(red: color.x, green: color.y, blue: color.z, alpha: 1)
        })
        #endif
    }
}

extension View {
    func cardBackground() -> some View {
        modifier(CardBackground(shape: .rect(cornerRadius: 20)))
    }

    /// The backdrop of a page that opens with one big fact: a soft light behind the top, fading into the page.
    func pageGlow(_ color: Color) -> some View {
        background {
            Rectangle()
                .fill(.backdrop)
                .overlay(alignment: .top) {
                    EllipticalGradient(colors: [color.opacity(0.3), .clear])
                        .frame(height: 560)
                        .padding(.horizontal, -60)
                        .offset(y: -160)
                }
                .clipped()
                .ignoresSafeArea()
        }
    }
}
