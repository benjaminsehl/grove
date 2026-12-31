import Foundation

/// The colour of a light that isn't white, from 0 to 360 around the colour wheel and from 0 for white to 1.
struct LightHue: Codable, Equatable, Sendable {
    let degrees, saturation: Double

    /// Nil for anything close to white. Lights often report a warm white as a pale orange.
    init?(degrees: Double, saturation: Double) {
        guard saturation > 0.15, saturation >= 0.8 || !(15..<50).contains(degrees) else { return nil }
        self.degrees = degrees
        self.saturation = saturation
    }

    /// What is left of white light, in amounts of light. The strongest of the three is 1.
    var tint: SIMD3<Float> {
        SIMD3(channel(5), channel(3), channel(1))
    }

    private func channel(_ place: Double) -> Float {
        let turn = (place + degrees / 60).truncatingRemainder(dividingBy: 6)
        let shown = 1 - saturation * max(0, min(turn, 4 - turn, 1))
        return Float(shown <= 0.04045 ? shown / 12.92 : pow((shown + 0.055) / 1.055, 2.4))
    }
}

extension [Light] {
    /// What to multiply the light of white lamps by, for the colour of the ones that are on. The strongest part is 1.
    var tint: SIMD3<Float> {
        let sum = filter(\.state.isOn).reduce(SIMD3<Float>.zero) { sum, light in
            sum + (light.hue?.tint ?? .one) * Float(light.state.brightness ?? 1)
        }
        return sum.max() > 0 ? sum / sum.max() : .one
    }
}
