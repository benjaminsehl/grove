import Foundation

/// The light of a glow in a floor's picture.
struct GlowLight: Equatable, Sendable {
    let level: Double
    /// What to multiply the glow's red, green and blue by, as a screen counts them.
    let color: SIMD3<Double>

    /// - Parameter tint: what is left of white light.
    init(level: Double, tint: SIMD3<Float>) {
        self.level = level
        // Black when it is off, so a red lamp that goes out doesn't turn white on its way.
        color = level > 0 ? SIMD3(Self.shown(tint.x), Self.shown(tint.y), Self.shown(tint.z)) : .zero
    }

    private static func shown(_ light: Float) -> Double {
        let light = Double(light)
        return light <= 0.0031308 ? 12.92 * light : 1.055 * pow(light, 1 / 2.4) - 0.055
    }
}
