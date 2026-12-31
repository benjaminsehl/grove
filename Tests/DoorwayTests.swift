import Foundation
import simd
import Testing
@testable import Home

struct DoorwayTests {
    /// A doorway ahead to the left, one behind that crosses the seam of the picture, and a narrow one to the right.
    private func scene() throws -> RoomPicture.Scene {
        let json = #"""
        {"width": 1024, "lights": [{"file": "day.mov", "mean": 0.1}], "key": 1, "white": [1, 1, 1], "yaw": 0.5, "pitch": 0, "north": 1.5,
         "next": "next.mov", "doors": [
          {"to": "Kitchen", "corners": [[-1, 0.3], [-0.5, 0.3], [-0.5, -0.6], [-1, -0.6]], "lights": [
            {"room": "Kitchen", "words": ["island"], "mean": 0.03}, {"room": "Kitchen", "words": ["sconce"], "mean": 0.01}], "mean": 0.02},
          {"to": "Hall", "corners": [[-3, 0.3], [2.8, 0.3], [2.8, -0.8], [-3, -0.8]]},
          {"to": "Den", "corners": [[1, 0.2], [1.03, 0.2], [1.03, -0.4], [1, -0.4]]}]}
        """#
        return try JSONDecoder().decode(RoomPicture.Scene.self, from: Data(json.utf8))
    }

    @Test func `a finger finds the doorway it points through`() throws {
        let scene = try scene()
        func door(_ yaw: Float, _ pitch: Float) -> String? {
            scene.doorway(toward: RoomCamera(yaw: yaw, pitch: pitch).forward, finger: 0.03)?.to
        }
        #expect(door(-0.75, 0) == "Kitchen" && door(-0.98, -0.55) == "Kitchen")
        #expect(door(3.1, 0) == "Hall" && door(-3.1, -0.7) == "Hall" && door(2.9, 0.1) == "Hall")
        #expect(door(0, 0) == nil && door(-0.75, 0.6) == nil && door(-0.75, -0.9) == nil)
        #expect(door(1.05, 0) == "Den", "just beside a narrow one")
        #expect(door(-0.75 + .pi, 0) == nil, "the opposite wall")
    }

    @Test func `the light beyond a doorway follows the real lights there`() throws {
        let kitchen = Room(id: "k", name: "Kitchen", lights: [
            Light(id: "1", name: "Island Pendants", isDimmable: true, state: .on(brightness: 0.8)),
            Light(id: "2", name: "Sconces", isDimmable: true, state: .off),
        ], scenes: [])
        let levels = try scene().levelsBeyond(in: House(floors: [Floor(id: "m", name: "Main", rooms: [kitchen])], scenes: []))
        #expect(levels.count == 1 && abs(levels[0] - 0.6) < 0.001, "only the doorway that says which lights are beyond it")
    }

    @Test func `a bright room seen from a dark one is held back, and still dims`() throws {
        let scene = try scene()
        #expect(scene.strengthsBeyond(for: [1], in: [3]) == [1], "from a bright room")
        let full = scene.strengthsBeyond(for: [1], in: [0.01])[0], half = scene.strengthsBeyond(for: [0.5], in: [0.01])[0]
        #expect(full < 0.3 && half < full && half > 0)
        #expect(scene.strengthsBeyond(for: [0], in: [0.01]) == [0])
    }

    @Test func `someone keeps facing the way they walked`() throws {
        let scene = try scene()
        let door = try #require(scene.doors?.first)
        let heading = try #require(scene.heading(through: door))
        #expect(abs(heading - (-0.75 - 1.5)) < 0.01)
        #expect(scene.arrival(heading: heading) == heading + 1.5)
        #expect(scene.arrival(heading: nil) == 0.5)
    }

    @Test(arguments: [(0.4, 2.1), (-3, 3), (0.44, -2.27), (1, 1)] as [(Float, Float)])
    func `the view turns the short way to the main part of the room`(start: Float, goal: Float) {
        var turn = RoomTurn(from: start, to: goal), yaws = [start]
        while !turn.isDone, yaws.count < 200 { yaws.append(turn.step(0.016)) }
        #expect(yaws.count < 80, "little more than a second at most")
        #expect(abs((yaws[yaws.count - 1] - goal).remainder(dividingBy: 2 * .pi)) < 0.001)
        #expect(abs(yaws[yaws.count - 1] - start) <= .pi + 0.001)
        #expect(zip(yaws, yaws.dropFirst()).allSatisfy { abs($1 - $0) < 0.08 }, "no jump")
    }

    @Test func `steps to a doorway turn the short way round`() throws {
        let hall = try #require(try scene().doors?[1])
        let start = RoomCamera(yaw: -2.5, pitch: 0)
        var camera = start
        var steps = 0
        while !camera.approach(start.facing(hall), 0.016), steps < 200 { steps += 1 }
        #expect(steps < 60, "about a second at most")
        #expect(camera.yaw < -2.5 && camera.yaw > -3.5)
        #expect(dot(camera.forward, hall.middle) > 0.999)
    }
}
