import Foundation

/// The light of each lamp in a picture, as amounts of red, green and blue, moving smoothly to where it should be.
struct LampFade {
    private(set) var lights: [SIMD3<Float>]
    private var wanted: [SIMD3<Float>]

    init(_ lights: [SIMD3<Float>]) {
        self.lights = lights
        wanted = lights
    }

    /// How bright each lamp is.
    var levels: [Float] { lights.map { $0.max() } }

    /// Sets a new goal. Returns whether it differs from the last one.
    mutating func aim(at lights: [SIMD3<Float>]) -> Bool {
        guard lights != wanted else { return false }
        wanted = lights
        return true
    }

    /// Moves a little closer. Returns whether anything changed.
    mutating func step(_ seconds: Float) -> Bool {
        guard lights != wanted else { return false }
        let share = 1 - exp(-12 * seconds)
        lights = zip(lights, wanted).map { light, wanted in
            let rest = wanted - light
            return max(rest.max(), -rest.min()) < 0.004 ? wanted : light + rest * share
        }
        return true
    }

    var isSettled: Bool { lights == wanted }
}
