import SwiftUI

/// How the pictures of the floors get dark. They are made in dim daylight, so at night a dark blue goes over them, under
/// the light of the lamps.
enum Nightfall {
    /// How much of the picture is gone at night. The lights in `Floors` are made for this shade and color.
    static let shade = 0.72
    static let color = SIMD3(0.03, 0.045, 0.08)

    /// Lamps add less to a floor that isn't dark. A picture that never gets dark has light of its own strength.
    static func lampShare(in darkness: Double?) -> Double { darkness.map { 0.65 + 0.35 * $0 } ?? 1 }
}

extension ShapeStyle where Self == Color {
    static var nightfall: Color { Color(red: Nightfall.color.x, green: Nightfall.color.y, blue: Nightfall.color.z) }
}

extension EnvironmentValues {
    /// How dark it is around the house, from 0 to 1. Nil for pictures that always look the same.
    @Entry var darkness: Double?
}
