import CoreGraphics
import simd
import Testing
@testable import Home

struct HouseFlightTests {
    private let size = SIMD2<Float>(393, 852)

    /// A made-up picture of a floor, taken from behind and to the left, with one room.
    private func flight() -> (HouseFlight, FloorScene.Relief, SIMD2<Float>) {
        let forward = normalize(SIMD3<Float>(0.25, 0.6, -0.76)), right = normalize(cross(forward, [0, 0, 1]))
        let place = CGRect(x: -11, y: -9, width: 22, height: 17), stand = SIMD2<Float>(10, 5)
        let relief = FloorScene.Relief(
            file: "", eye: SIMD3(7, 4, 0) - forward * 42, right: right, up: cross(right, forward), forward: forward,
            focal: 42, near: 27, far: 55
        )
        let frame = CGRect(x: 16, y: 260, width: 361, height: 361 * place.height / place.width)
        return (HouseFlight(relief: relief, place: place, frame: frame, stand: stand), relief, stand)
    }

    /// The picture's own camera says where a place falls in the picture. The flight has to start there, or the house jumps.
    @Test func `it starts exactly where the picture is`() {
        let (flight, relief, stand) = flight()
        let floor = SIMD3<Float>(stand.x, stand.y, 0), from = floor - relief.eye
        let metres = SIMD2(dot(from, relief.right), -dot(from, relief.up)) / dot(from, relief.forward) * relief.focal
        let point = flight.middle + metres * flight.scale
        let shown = (flight.view(at: 0, in: size).project(floor) * [1, -1] + 1) / 2 * size
        #expect(distance(shown, point) < 0.5)
    }

    @Test func `it ends where the room's picture was taken, looking the same way`() {
        let (flight, relief, stand) = flight()
        let view = flight.view(at: 1, in: size), camera = RoomCamera(yaw: relief.yaw, pitch: -0.08)
        #expect(distance(view.eye, [stand.x, stand.y, 1.5]) < 0.001)
        #expect(distance(view.forward, camera.forward) < 0.001)
        #expect(distance(view.reach, 1 / camera.reach(in: size)) < 0.001)
        #expect(length(view.shift) < 0.001)
    }

    @Test func `it gets closer all the way, without a jump`() {
        let (flight, _, _) = flight()
        let steps = (0...200).map { flight.view(at: Float($0) / 200, in: size).eye }
        let left = steps.map { distance($0, flight.end) }
        #expect(zip(left, left.dropFirst()).allSatisfy { $1 <= $0 + 0.02 })
        #expect(zip(steps, steps.dropFirst()).allSatisfy { distance($0, $1) < 1.5 })
    }
}
