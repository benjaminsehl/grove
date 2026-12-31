import simd

/// A calm turn to the main part of a room, for someone who came in facing a wall. It starts and ends gently.
struct RoomTurn {
    private let start, angle, length: Float
    private var time: Float = 0

    /// Turns the short way round. A longer way takes a little longer.
    init(from yaw: Float, to goal: Float) {
        start = yaw
        angle = (goal - yaw).remainder(dividingBy: 2 * .pi)
        length = 0.6 + 0.6 * abs(angle) / .pi
    }

    var isDone: Bool { time >= length }

    /// The yaw after some more seconds.
    mutating func step(_ seconds: Float) -> Float {
        time = min(time + seconds, length)
        return start + angle * simd_smoothstep(0, length, time)
    }
}
