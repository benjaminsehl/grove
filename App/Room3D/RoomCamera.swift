import simd

/// Where someone standing in a room looks. Z is up, and yaw 0 looks along Y.
struct RoomCamera: Equatable {
    var yaw: Float
    var pitch: Float
    var zoom: Float = 1
    /// Whether controls lie over the bottom of the picture.
    var hasControlsBelow = false

    var forward: SIMD3<Float> { [sin(yaw) * cos(pitch), cos(yaw) * cos(pitch), sin(pitch)] }
    var right: SIMD3<Float> { [cos(yaw), -sin(yaw), 0] }
    var up: SIMD3<Float> { cross(right, forward) }

    /// Half the width and height of the view, one metre ahead.
    func reach(in size: SIMD2<Float>) -> SIMD2<Float> {
        let aspect = size.x / max(size.y, 1)
        // A tall screen shows more floor and ceiling, or it would only see a narrow strip of the room.
        let tall = min(max(0.62, 0.53 / aspect), 1.3) * zoom
        return [tall * aspect, tall]
    }

    /// How far the middle of the view sits above the middle of a tall screen, so controls below don't hide it.
    func lift(in size: SIMD2<Float>) -> Float {
        hasControlsBelow && size.x < size.y ? 0.2 : 0
    }

    /// What lies under a point of the screen.
    func direction(through point: SIMD2<Float>, in size: SIMD2<Float>) -> SIMD3<Float> {
        let reach = reach(in: size)
        let across = 2 * point.x / max(size.x, 1) - 1, above = 1 - 2 * point.y / max(size.y, 1) - lift(in: size)
        return normalize(forward + right * reach.x * across + up * reach.y * above)
    }

    /// The angle that a length on the screen covers.
    func angle(of points: Float, in size: SIMD2<Float>) -> Float {
        points * 2 * reach(in: size).y / max(size.y, 1)
    }

    /// Steps up to a doorway in the picture.
    func facing(_ door: Doorway) -> RoomCamera {
        let middle = door.middle
        var camera = self
        camera.yaw = atan2(middle.x, middle.y)
        camera.pitch = asin(middle.z)
        camera.zoom = min(zoom, 0.55)
        return camera
    }

    /// Moves a little closer to another view, turning the short way round. Returns whether it got there.
    mutating func approach(_ other: RoomCamera, _ seconds: Float) -> Bool {
        let share = 1 - exp(-9 * seconds), turn = (other.yaw - yaw).remainder(dividingBy: 2 * .pi)
        yaw += turn * share
        pitch += (other.pitch - pitch) * share
        zoom += (other.zoom - zoom) * share
        return abs(turn) + abs(other.pitch - pitch) + abs(other.zoom - zoom) < 0.01
    }

    /// Turns the view by a finger's movement, so the room follows the finger.
    mutating func look(by points: SIMD2<Float>, in size: SIMD2<Float>) {
        yaw -= angle(of: points.x, in: size)
        pitch = min(max(pitch + angle(of: points.y, in: size), -1.3), 1.1)
    }
}
