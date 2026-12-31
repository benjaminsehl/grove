import CoreGraphics
import Observation
import simd

/// From where the house is seen, always looking at its middle. A finger turns it, and it rolls on a little when let go.
/// Places are in metres: x to the right on the plan, y toward the back, z up.
@MainActor
@Observable
final class HouseOrbit {
    /// Which way it is seen from, in radians. 0 is the back of the house, and half a turn the front.
    private(set) var turn = start.turn
    /// How high it is seen from. Almost a quarter turn is right from above.
    private(set) var height = start.height
    private(set) var distance = start.distance
    /// Whether a finger moves it now.
    private(set) var isHeld = false

    /// How fast it rolls on, in radians a second.
    @ObservationIgnored private var speed = SIMD2<Float>.zero
    /// A side it turns to by itself.
    private(set) var goal: Float?

    private static let start: (turn: Float, height: Float, distance: Float) = (-0.42, 0.66, 51)
    private static let heights: ClosedRange<Float> = 0.16...1.53
    private static let distances: ClosedRange<Float> = 20...75
    /// How far a point of the screen turns it.
    private static let pace: Float = 0.0073

    /// From the middle of the house to the eye.
    var toEye: SIMD3<Float> { [sin(turn) * cos(height), cos(turn) * cos(height), sin(height)] }
    var eye: SIMD3<Float> { Self.middle + toEye * distance }
    private var right: SIMD3<Float> { [-cos(turn), sin(turn), 0] }
    private var up: SIMD3<Float> { cross(toEye, right) }

    // MARK: Fingers

    func drag(by points: CGSize) {
        isHeld = true
        goal = nil
        speed = .zero
        move(by: SIMD2(Float(points.width), Float(points.height)) * Self.pace)
    }

    /// Lets go, with how many points a second the finger was moving.
    func release(at velocity: CGSize = .zero) {
        isHeld = false
        speed = SIMD2(Float(velocity.width), Float(velocity.height)) * Self.pace
    }

    func zoom(by scale: Float) {
        goal = nil
        distance = min(max(distance / scale, Self.distances.lowerBound), Self.distances.upperBound)
    }

    func reset() {
        speed = .zero
        goal = Self.start.turn
        (height, distance) = (Self.start.height, Self.start.distance)
    }

    /// Turns until this spot shows, unless it does already or a finger holds the house.
    func show(_ spot: CameraSpot) {
        guard !isHeld, !sees(spot, by: 0.35) else { return }
        speed = .zero
        goal = spot.facing.y < 0 ? .pi + 0.4 : Self.start.turn
    }

    private func move(by angles: SIMD2<Float>) {
        turn += angles.x
        height = min(max(height + angles.y * 0.7, Self.heights.lowerBound), Self.heights.upperBound)
    }

    /// Moves on by itself. Returns whether there is more to come.
    func step(_ seconds: Float) -> Bool {
        if let goal {
            let left = (goal - turn).remainder(dividingBy: 2 * .pi)
            turn += left * (1 - exp(-5.5 * seconds))
            if abs(left) < 0.003 { self.goal = nil }
        } else if !isHeld, length(speed) > 0.02 {
            move(by: speed * seconds)
            speed *= exp(-3.7 * seconds)
        } else {
            return false
        }
        return true
    }

    // MARK: What it sees

    /// Whether a spot is on this side of the house. `margin` goes from 0, just around the corner, to 1.
    func sees(_ spot: CameraSpot, by margin: Float = 0.06) -> Bool {
        dot(normalize(SIMD3(spot.facing, 0.3)), toEye) > margin
    }

    /// How a view of this size sees the property.
    func projection(in size: SIMD2<Float>) -> simd_float4x4 {
        let near = max(0.5, distance - 70), far = distance + 90
        // A wide screen has less room above and below, so the house fills more of it.
        let lens: Float = (size.x > size.y ? 4.05 : 3.6) * min(size.x, size.y)
        let depth = far / (near - far)
        let lensMatrix = simd_float4x4(columns: (
            [lens / size.x, 0, 0, 0], [0, lens / size.y, 0, 0], [0, 0, depth, -1], [0, 0, near * depth, 0]
        ))
        let eye = eye, right = right, up = up, back = toEye
        let turned = simd_float4x4(columns: (
            [right.x, up.x, back.x, 0], [right.y, up.y, back.y, 0], [right.z, up.z, back.z, 0],
            [-dot(right, eye), -dot(up, eye), -dot(back, eye), 1]
        ))
        return lensMatrix * turned
    }

    /// Where a place on the property is in a view of this size.
    func point(of place: SIMD3<Float>, in size: CGSize) -> CGPoint {
        let size = SIMD2(Float(max(size.width, 1)), Float(max(size.height, 1)))
        let clip = projection(in: size) * SIMD4(place, 1)
        return CGPoint(x: CGFloat((clip.x / clip.w + 1) / 2 * size.x), y: CGFloat((1 - clip.y / clip.w) / 2 * size.y))
    }
}
