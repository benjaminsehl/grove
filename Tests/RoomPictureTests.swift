import Foundation
import simd
import Testing
@testable import Home

struct RoomPictureTests {
    /// Every room that has a picture. There can be none.
    static func folders() throws -> [URL] {
        let rooms = try #require(Bundle.main.resourceURL).appending(path: "Rooms")
        let folders = (try? FileManager.default.contentsOfDirectory(at: rooms, includingPropertiesForKeys: nil)) ?? []
        return folders.filter { FileManager.default.fileExists(atPath: $0.appending(path: RoomPicture.file).path) }
    }

    static func scene(in folder: URL) throws -> RoomPicture.Scene {
        try JSONDecoder().decode(RoomPicture.Scene.self, from: Data(contentsOf: folder.appending(path: RoomPicture.file)))
    }

    /// A made-up room with a window, a pendant and a lamp on each side of the bed.
    private func bedroom() throws -> RoomPicture.Scene {
        let json = #"""
        {"width": 1024, "key": 1.1, "white": [1, 1, 0.98], "yaw": 0, "pitch": 0, "lights": [
          {"file": "day.mov", "mean": 0.25},
          {"file": "pendant.mov", "mean": 0.06, "room": "Bedroom", "words": ["main", "pendant"]},
          {"file": "left.mov", "mean": 0.005, "room": "Bedroom", "words": ["left", "Sam's"]},
          {"file": "right.mov", "mean": 0.004, "room": "Bedroom", "words": ["right", "Alex's"]}]}
        """#
        return try JSONDecoder().decode(RoomPicture.Scene.self, from: Data(json.utf8))
    }

    private func house(_ lights: [Light], in room: String = "Bedroom") -> House {
        House(floors: [Floor(id: "f", name: "Upstairs", rooms: [Room(id: "r", name: room, lights: lights, scenes: [])])], scenes: [])
    }

    @Test func `a room without a picture has no folder`() {
        #expect(RoomPicture.folder(for: Room(id: "r", name: "Attic", lights: [], scenes: [])) == nil)
    }

    @Test(arguments: [
        ["Bedroom Main Lights", "Sam's Lamp", "Alex's Lamp"], ["Pendant", "Left Lamp", "Right Lamp"], ["Main Lights", "Sam’s Lamp", "Alex’s Lamp"],
    ])
    func `each bedside lamp lights its own side of the bed`(names: [String]) throws {
        let scene = try bedroom()
        for (lit, map) in zip(names, ["pendant.mov", "left.mov", "right.mov"]) {
            let lights = names.map { name in
                Light(id: name, name: name, isDimmable: true, state: name == lit ? .on(brightness: 0.6) : .off)
            }
            let levels = zip(scene.lights.map(\.file), scene.levels(of: "Bedroom", in: house(lights))).filter { $0.0 != "day.mov" }
            #expect(levels.allSatisfy { $0.1 == ($0.0 == map ? 0.6 : 0) })
        }
    }

    @Test func `every layer of a picture is there, daylight or the main light first`() throws {
        for folder in try Self.folders() {
            let scene = try Self.scene(in: folder)
            #expect(scene.lights.first?.file == "day.mov")
            #expect(scene.lights.count <= 8 && scene.doorwaysFit)
            #expect(scene.lights.allSatisfy { FileManager.default.fileExists(atPath: folder.appending(path: $0.file).path) })
            #expect(FileManager.default.fileExists(atPath: folder.appending(path: RoomPicture.still).path))
            if let air = scene.air {
                #expect(scene.hasDaylight && air.sky > 0)
                #expect(FileManager.default.fileExists(atPath: folder.appending(path: air.file).path))
            }
        }
    }

    @Test func `a finger on any lamp finds that lamp`() throws {
        for folder in try Self.folders() {
            let scene = try Self.scene(in: folder)
            for (place, layer) in scene.lights.enumerated() where layer.room != nil {
                for spot in layer.spots ?? [] {
                    let direction = RoomCamera(yaw: spot.x, pitch: spot.y).forward
                    #expect(scene.lamp(toward: direction, finger: 0.05) == place, "\(folder.lastPathComponent): \(layer.file)")
                }
            }
        }
    }

    @Test func `a room without a window follows a real light in place of the sun`() throws {
        let json = #"{"width": 1024, "lights": [{"file": "day.mov", "mean": 0.1, "room": "Hall"}], "key": 1, "white": [1, 1, 1], "yaw": 0, "pitch": 0}"#
        let scene = try JSONDecoder().decode(RoomPicture.Scene.self, from: Data(json.utf8))
        let light = Light(id: "1", name: "Hall Lights", isDimmable: true, state: .on(brightness: 0.5))
        let hall = Room(id: "h", name: "Hall", lights: [light], scenes: [])
        let house = House(floors: [Floor(id: "b", name: "Basement", rooms: [hall])], scenes: [])
        #expect(scene.levels(of: "Hall", in: house) == [0.5])
        #expect(scene.strengths(for: [0.5]) == [0.5])
        #expect(scene.strengths(for: [0])[0] > 0, "a dark room is still faintly there")
    }

    @Test func `a room is faintly there with its lights off at night`() throws {
        let scene = try bedroom(), dark = scene.strengths(for: [0, 0, 0, 0])
        #expect(dark[0] * scene.lights[0].mean > 0.00039)
    }

    @Test func `one light for both lamps lights both`() throws {
        let json = #"""
        {"width": 1024, "key": 1, "white": [1, 1, 1], "yaw": 0, "pitch": 0, "lights": [{"file": "day.mov", "mean": 0.1},
          {"file": "south.mov", "mean": 0.01, "room": "Hall", "words": ["south", "lamps"]},
          {"file": "north.mov", "mean": 0.01, "room": "Hall", "words": ["north", "lamps"]}]}
        """#
        let scene = try JSONDecoder().decode(RoomPicture.Scene.self, from: Data(json.utf8))
        let lamps = Light(id: "l", name: "Lamps", isDimmable: true, state: .on(brightness: 0.8))
        #expect(scene.levels(of: "Hall", in: house([lamps], in: "Hall")).dropFirst() == [0.8, 0.8])
    }

    @Test(arguments: ["Sam's Room", "Sam’s Room"])
    func `a room follows its lights whichever apostrophe its name has`(name: String) throws {
        let json = #"""
        {"width": 1024, "key": 1, "white": [1, 1, 1], "yaw": 0, "pitch": 0, "lights": [{"file": "day.mov", "mean": 0.1},
          {"file": "lantern.mov", "mean": 0.01, "room": "Sam's Room", "words": ["main"]}]}
        """#
        let scene = try JSONDecoder().decode(RoomPicture.Scene.self, from: Data(json.utf8))
        let light = Light(id: "1", name: "Main Lights", isDimmable: true, state: .on(brightness: 0.5))
        #expect(scene.levels(of: name, in: house([light], in: name))[1] == 0.5)
    }

    @Test(arguments: ["", "Spotlight"])
    func `a room with a light on is never dark, even when its picture doesn't know the light`(name: String) throws {
        let scene = try bedroom()
        let lights = [
            Light(id: "1", name: name, isDimmable: true, state: .on(brightness: 0.8)),
            Light(id: "2", name: "Pendant", isDimmable: true, state: .off),
        ]
        #expect(scene.levels(of: "Bedroom", in: house(lights)).dropFirst().allSatisfy { $0 == 0.4 })
    }

    @Test func `the picture brightens for a dark room, and turns warm when only lamps are on`() throws {
        let scene = try bedroom()
        let day = scene.strengths(for: [1, 0, 0, 0]), night = scene.strengths(for: [0, 0, 1, 1])
        #expect(day[0] == 1)
        #expect(scene.exposure(for: night) > scene.exposure(for: day) * 3)
        #expect(simd_distance(scene.whiteBalance(for: day), scene.white) < 0.01)
        #expect(scene.whiteBalance(for: night).z > scene.whiteBalance(for: day).z)
    }

    @Test func `windows show the weather, which only moves while something falls`() {
        func weather(_ outdoors: Outdoors, isMoving: Bool = true) -> RoomWeather {
            RoomWeather(HouseLight(at: .now, sunrise: nil, sunset: nil, outdoors: outdoors), isMoving: isMoving)
        }
        let snow = weather(Outdoors(clouds: 1, falling: .snow, isWhite: true))
        #expect(snow.isMoving && snow.snow == 1 && snow.rain == 0 && snow.outside == [1, 0, 1, 1])
        #expect(weather(Outdoors(falling: .heavyRain)).rain > weather(Outdoors(falling: .rain)).rain)
        #expect(!weather(Outdoors(clouds: 1, isFoggy: true)).isMoving)
        #expect(!weather(Outdoors(falling: .snow), isMoving: false).isMoving, "nothing moves for someone who asked for less motion")
    }

    @Test func `a phone sees enough of the room from side to side, and a wide screen sees it as before`() {
        let camera = RoomCamera(yaw: 0, pitch: 0)
        #expect(abs(camera.reach(in: [430, 932]).x - 0.53) < 0.001)
        #expect(camera.reach(in: [1180, 820]).y == 0.62)
    }

    @Test func `the view moves up only when controls lie below it`() {
        let covered = RoomCamera(yaw: 0, pitch: 0, hasControlsBelow: true)
        #expect(covered.lift(in: [430, 932]) > 0)
        #expect(covered.lift(in: [1180, 820]) == 0)
        #expect(RoomCamera(yaw: 0, pitch: 0).lift(in: [430, 932]) == 0)
    }

    @Test func `lamps fade and then settle`() {
        var fade = LampFade([.zero, .one])
        #expect(fade.isSettled)
        let changedForSame = fade.aim(at: [.zero, .one]), changedForNew = fade.aim(at: [.one, .zero])
        #expect(!changedForSame && changedForNew)
        let moved = fade.step(0.05)
        #expect(moved && !fade.isSettled && fade.levels[0] > 0 && fade.levels[0] < 1)
        for _ in 0..<40 { _ = fade.step(0.05) }
        #expect(fade.levels == [1, 0] && fade.isSettled)
    }

    @Test func `a red light makes its part of the picture red, and daylight stays white`() throws {
        var pendant = Light(id: "p", name: "Pendant", isDimmable: true, state: .on(brightness: 1))
        pendant.hue = LightHue(degrees: 0, saturation: 1)
        let tints = try bedroom().tints(of: "Bedroom", in: house([pendant]))
        #expect(tints[0] == .one && tints[1].x == 1 && tints[1].y < 0.1)
    }
}
