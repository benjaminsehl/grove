import CoreGraphics
import simd

/// The way from the house on the first screen into one of its rooms. It starts exactly where the picture is, and ends
/// where the room's own picture was taken, looking the same way.
struct HouseFlight {
    let relief: FloorScene.Relief
    /// Points on the screen for a metre in the picture, and where the middle of the picture is.
    let scale: Float
    let middle: SIMD2<Float>
    /// Where the look-around stands, in metres.
    let end: SIMD3<Float>

    init(relief: FloorScene.Relief, place: CGRect, frame: CGRect, stand: SIMD2<Float>) {
        self.relief = relief
        let scale = frame.width / place.width
        self.scale = Float(scale)
        middle = [Float(frame.minX - place.minX * scale), Float(frame.minY - place.minY * scale)]
        end = [stand.x, stand.y, 1.5]
    }

    struct View {
        var eye, forward, right, up: SIMD3<Float>
        /// How much something one metre wide and one metre away fills of half the screen.
        var reach: SIMD2<Float>
        /// How far the middle of the view is from the middle of the screen, in halves of the screen.
        var shift: SIMD2<Float>

        /// Where a place in the house falls on the screen, from -1 to 1, with up positive.
        func project(_ place: SIMD3<Float>) -> SIMD2<Float> {
            let from = place - eye
            return SIMD2(dot(from, right), dot(from, up)) / dot(from, forward) * reach + shift
        }
    }

    /// The view after a part of the way, from 0 to 1.
    func view(at progress: Float, in size: SIMD2<Float>) -> View {
        let there = RoomCamera(yaw: relief.yaw, pitch: -0.08)
        let far = relief.focal, half = size / 2
        let away = ease(progress / 0.9)
        // Each step brings the room closer by the same share, so the speed looks even all the way.
        let distance = progress < 0.9 ? far * pow(0.012, pow(away, 1.15)) : 0
        let target = mix(relief.eye + relief.forward * far, end, t: part(progress, 0, 0.55))
        let camera = RoomCamera(yaw: relief.yaw, pitch: simd_mix(relief.pitch, there.pitch, part(progress, 0.3, 0.95)))
        let start = far * scale / half, last = 1 / there.reach(in: size), widening = part(progress, 0.25, 1)
        return View(
            eye: target - camera.forward * distance, forward: camera.forward, right: camera.right, up: camera.up,
            reach: start * SIMD2(pow(last.x / start.x, widening), pow(last.y / start.y, widening)),
            shift: (middle - half) / half * [1, -1] * (1 - part(progress, 0, 0.4))
        )
    }

    private func ease(_ time: Float) -> Float {
        let time = min(max(time, 0), 1)
        return time * time * (3 - 2 * time)
    }

    private func part(_ time: Float, _ from: Float, _ to: Float) -> Float { ease((time - from) / (to - from)) }
}
