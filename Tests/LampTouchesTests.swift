import Foundation
import simd
import Testing
@testable import Home

@MainActor
struct LampTouchesTests {
    /// A pendant straight ahead, a small lamp to its right, and a switch behind.
    private let scene: RoomPicture.Scene
    private let ahead = RoomCamera(yaw: 0, pitch: 0).forward

    init() throws {
        let json = #"""
        {"width": 1024, "lights": [{"file": "day.mov", "mean": 0.1},
          {"name": "Pendant", "file": "a.mov", "mean": 0.1, "room": "Den", "words": ["pendant"], "spots": [[0, 0, 0.2]]},
          {"name": "Lamp", "file": "b.mov", "mean": 0.1, "room": "Den", "words": ["lamp"], "spots": [[0.3, 0, 0.01]]},
          {"name": "Wall", "file": "c.mov", "mean": 0.1, "room": "Den", "words": ["wall"], "spots": [[3.1, 0, 0.1], [-2.5, 0, 0.1]]},
          {"name": "Other", "file": "d.mov", "mean": 0.1, "spots": [[1.5, 0, 0.1]]}],
         "key": 1, "white": [1, 1, 1], "yaw": 0, "pitch": 0}
        """#
        scene = try JSONDecoder().decode(RoomPicture.Scene.self, from: Data(json.utf8))
    }

    private var house: House {
        House(floors: [Floor(id: "f", name: "Main", rooms: [Room(id: "den", name: "Den", lights: [
            Light(id: "p", name: "Pendant", isDimmable: true, state: .on(brightness: 0.5)),
            Light(id: "l", name: "Lamp", isDimmable: true, state: .off),
            Light(id: "w", name: "Wall Lights", isDimmable: false, state: .off),
        ], scenes: [])])], scenes: [])
    }

    @Test func `a finger finds the nearest lamp, and small ones are easier to hit than they look`() {
        func lamp(_ yaw: Float, _ pitch: Float = 0) -> Int? {
            scene.lamp(toward: RoomCamera(yaw: yaw, pitch: pitch).forward, finger: 0.06)
        }
        #expect(lamp(0) == 1 && lamp(0.15, 0.1) == 1)
        #expect(lamp(0.3) == 2 && lamp(0.35) == 2)
        #expect(lamp(0.4) == nil)
        #expect(lamp(3.1) == 3 && lamp(-3.13) == 3 && lamp(-2.5) == 3, "both lamps of a layer, across the seam too")
    }

    @Test(arguments: [SIMD2<Float>(430, 932), SIMD2(1180, 820)], [true, false])
    func `a point on the screen looks where the picture is drawn`(size: SIMD2<Float>, hasControls: Bool) {
        let camera = RoomCamera(yaw: 1, pitch: 0.2, hasControlsBelow: hasControls)
        let middle = SIMD2(size.x / 2, size.y * (1 - camera.lift(in: size)) / 2)
        #expect(simd_distance(camera.direction(through: middle, in: size), camera.forward) < 0.001)
        let right = camera.direction(through: middle + [40, 0], in: size)
        #expect(dot(right, camera.right) > 0 && abs(dot(right, camera.up)) < 0.001)
        #expect(dot(camera.direction(through: middle - [0, 40], in: size), camera.up) > 0, "the top of the screen is up")
    }

    @Test func `a tap switches the lamp and names it`() async throws {
        let service = StubHouseService(.confirms, house: house)
        let touches = LampTouches(scene: scene, store: try await HouseStore.live(service))
        #expect(touches.tap(toward: ahead, finger: 0.05))
        #expect(touches.lamp?.name == "Pendant")
        try await eventually { await service.commands == [.turnOff(["p"])] }
        #expect(touches.tap(toward: RoomCamera(yaw: 3.1, pitch: 0).forward, finger: 0.05))
        try await eventually { await service.commands.last?.expectedStates.keys.sorted() == ["w"] }
        // Neither an empty wall nor a lamp that the house doesn't have.
        #expect(!touches.tap(toward: RoomCamera(yaw: 0.8, pitch: 0).forward, finger: 0.05))
        #expect(!touches.tap(toward: RoomCamera(yaw: 1.5, pitch: 0).forward, finger: 0.05))
        #expect(touches.taps == 2)
    }

    @Test func `a drag dims from where the lamp was, and turns back at once at the top`() async throws {
        let service = StubHouseService(.confirms, house: house)
        let store = try await HouseStore.live(service)
        let touches = LampTouches(scene: scene, store: store)
        #expect(touches.startDrag(toward: ahead, finger: 0.05))
        touches.drag(up: 28)
        #expect(store.house?.lights.first?.state.brightness == 0.6)
        #expect(touches.lamp?.status == "60%")
        touches.drag(up: 900)
        #expect(touches.isAtEnd)
        touches.drag(up: -56)
        #expect(store.house?.lights.first?.state.brightness == 0.8)
        touches.endDrag()
        try await eventually { await service.commands.last == .dim(["p"], to: 0.8) }
    }

    @Test func `a drag from a light that can't dim looks around instead`() async throws {
        let store = try await HouseStore.live(StubHouseService(.confirms, house: house))
        let touches = LampTouches(scene: scene, store: store)
        #expect(!touches.startDrag(toward: RoomCamera(yaw: 3.1, pitch: 0).forward, finger: 0.05))
        #expect(!touches.startDrag(toward: RoomCamera(yaw: 0.8, pitch: 0).forward, finger: 0.05))
    }

    @Test func `VoiceOver gets every lamp the house has, once`() {
        #expect(scene.lamps(in: house).map(\.name) == ["Pendant", "Lamp", "Wall Lights"])
    }
}
