import Foundation
import simd

/// Counts the sides a piece of furniture has been photographed from, seen from above. It works out where the piece is
/// from where the cameras point, so it doesn't need the depth sensor.
nonisolated struct SideCoverage {
    static let sides = 12

    private var cameras: [(position: SIMD2<Float>, direction: SIMD2<Float>)] = []

    mutating func add(_ camera: simd_float4x4) {
        let direction = SIMD2(-camera.columns.2.x, -camera.columns.2.z)
        // Looking straight down says nothing about which side this is.
        guard simd_length(direction) > 0.2 else { return }
        cameras.append((SIMD2(camera.columns.3.x, camera.columns.3.z), simd_normalize(direction)))
    }

    var covered: Int {
        guard let middle else { return min(cameras.count, 1) }
        let seen = cameras.map { camera in
            let out = camera.position - middle
            let side = Int((atan2(out.y, out.x) / (2 * .pi) * Float(Self.sides)).rounded(.down))
            return (side + Self.sides) % Self.sides
        }
        return Set(seen).count
    }

    /// The point nearest to every camera's line of sight, or nil until the cameras point different enough ways.
    private var middle: SIMD2<Float>? {
        var sum = simd_float2x2()
        var target = SIMD2<Float>()
        for camera in cameras {
            let across = SIMD2(-camera.direction.y, camera.direction.x)
            let weight = simd_float2x2(across * across.x, across * across.y)
            sum += weight
            target += weight * camera.position
        }
        return sum.determinant > 0.1 ? sum.inverse * target : nil
    }
}
