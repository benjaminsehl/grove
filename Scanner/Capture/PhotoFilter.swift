import Foundation
import simd

/// Picks when to take a photo: when the camera shows something the last photo didn't, and is steady enough to be sharp.
nonisolated struct PhotoFilter {
    /// How far the view may turn while the shutter is open. This much smears a full-resolution photo by about 7 pixels.
    private static let sharp = Float.pi / 1500
    /// Better than no photo at all, once one is long overdue.
    private static let usable = Float.pi / 360

    private var lastSeen: (camera: simd_float4x4, time: TimeInterval)?
    private var lastKept: simd_float4x4?
    private var fastInARow = 0

    /// The camera has been moving too fast for sharp photos for about a second.
    var isRushed: Bool { fastInARow >= 10 }

    /// Call this ten times a second, with where the camera is now and how long its shutter opens.
    mutating func keeps(_ camera: simd_float4x4, at time: TimeInterval, exposure: TimeInterval) -> Bool {
        defer { lastSeen = (camera, time) }
        guard let lastSeen, time > lastSeen.time else { return false }
        let steps = lastKept.map { Self.steps(from: $0, to: camera) } ?? 2
        guard steps >= 1 else { return false }

        let smear = Self.turn(from: lastSeen.camera, to: camera) * Float(exposure / (time - lastSeen.time))
        if smear <= Self.sharp {
            fastInARow = 0
        } else {
            fastInARow += 1
            guard steps >= 2, smear <= Self.usable else { return false }
        }
        lastKept = camera
        return true
    }

    /// How different two views are. At 1, it's time for another photo.
    private static func steps(from start: simd_float4x4, to end: simd_float4x4) -> Float {
        max(simd_distance(start.columns.3, end.columns.3) / 0.25, turn(from: start, to: end) / (.pi / 12))
    }

    private static func turn(from start: simd_float4x4, to end: simd_float4x4) -> Float {
        let turn = simd_quatf(start).inverse * simd_quatf(end)
        return 2 * acos(min(abs(turn.real), 1))
    }
}
