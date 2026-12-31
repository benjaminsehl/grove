import Foundation
import simd
import Testing
@testable import Home

struct RoomMomentTests {
    private let film = RoomMoment(name: .film, glow: "film.mov", width: nil, mean: 0.01, box: nil, layers: nil, screen: nil, yaw: nil)
    private let dinner = RoomMoment(name: .dinner, glow: "candles.mov", width: nil, mean: 0.01, box: nil, layers: nil, screen: nil, yaw: nil)
    private let show = RoomMoment(name: .show, glow: "show.mov", width: nil, mean: 0.01, box: nil, layers: nil, screen: nil, yaw: nil)
    private let painting = RoomMoment(name: .painting, glow: nil, width: nil, mean: 0, box: nil, layers: nil, screen: nil, yaw: nil)
    private let steam = RoomMoment(name: .steam, glow: nil, width: nil, mean: 0, box: nil, layers: nil, screen: nil, yaw: nil)

    private func moment(in room: Room.ID, of house: House, at date: Date = .now) throws -> RoomMoment.Kind? {
        house.moment(in: try #require(house.room(room)), of: [film, dinner, show, painting] + (room == "bathroom" ? [steam] : []), at: date)?.name
    }

    /// The demo house a while after someone ran some scenes there.
    private func house(after runs: [HouseScene.ID: TimeInterval], at date: Date) -> House {
        var house = House.demo
        for index in house.scenes.indices { house.scenes[index].lastRun = runs[house.scenes[index].id].map { date - $0 } }
        return house
    }

    @Test func `a film is on the screen once the projector is warm, also while it is paused`() throws {
        var house = House.demo.setting([
            "theatre.receiver": .media(.source("Apple TV")), "theatre.streamer": .media(.playing(true)), "theatre.projector": .projector(.on),
        ])
        #expect(try moment(in: "theatre", of: house) == .film)
        #expect(try moment(in: "gym", of: house) == nil)
        #expect(try moment(in: "theatre", of: house.setting(["theatre.streamer": .media(.playing(false))])) == .film)
        #expect(try moment(in: "theatre", of: house.setting(["theatre.projector": .projector(.off)])) == nil)
        house.projector?.change = .warming
        #expect(try moment(in: "theatre", of: house) == nil)
    }

    @Test func `the table is set from the scene for dinner until the next one, for two hours at most`() throws {
        let now = Date.now
        #expect(try moment(in: "living", of: .demo, at: now) == nil)
        #expect(try moment(in: "living", of: house(after: ["dinner": 600], at: now), at: now) == .dinner)
        #expect(try moment(in: "living", of: house(after: ["dinner": 600, "bedtime": 60], at: now), at: now) == nil)
        #expect(try moment(in: "living", of: house(after: ["dinner": 600, "arrive": 3600], at: now), at: now) == .dinner)
        #expect(try moment(in: "living", of: house(after: ["dinner": 10_800], at: now), at: now) == nil)
        let dark = house(after: ["dinner": 600], at: now).setting(["living.pendant": .light(.off)])
        #expect(try moment(in: "living", of: dark, at: now) == nil, "nobody eats in the dark")
    }

    @Test func `a TV shows what is on, or a painting, or nothing`() throws {
        var off = House.demo
        #expect(try moment(in: "living", of: off) == nil)
        for index in off.players.indices where off.players[index].id == "living.tv" { off.players[index].isShowingArt = true }
        #expect(try moment(in: "living", of: off) == .painting)
        let house = off.setting(["living.tv": .media(.power(true)), "gym.tv": .media(.playing(false))])
        #expect(try moment(in: "living", of: house) == .show)
        #expect(try moment(in: "gym", of: house) == .show, "a paused show stays on the screen")
        #expect(try moment(in: "living", of: house.setting(["living.tv": .media(.power(false))])) == nil)
        let theatre = try #require(house.theatreRoom)
        #expect(house.player(for: .show, in: theatre) == nil, "the theatre has its own film")
    }

    @Test func `the mirror steams up while the bathroom's fan runs`() throws {
        func house(isOn: Bool) throws -> House {
            var room = try #require(House.demo.room("bathroom"))
            room.fans = [Fan(id: "fan", name: "Exhaust Fan", state: isOn ? .on : .off)]
            return House(floors: [Floor(id: "up", name: "Upstairs", rooms: [room])], scenes: [])
        }
        #expect(try moment(in: "bathroom", of: house(isOn: true)) == .steam)
        #expect(try moment(in: "bathroom", of: house(isOn: false)) == nil)
    }

    @Test func `a painting is as bright as the light on it, and a screen has its own`() {
        let paper: [SIMD3<Float>] = [[0.4, 0.3, 0.2], [0.04, 0.03, 0.02]]
        let painting = RoomMoment.Screen(corners: [], light: 0, paper: paper, picture: nil)
        #expect(painting.white(in: [.zero, .zero]) == .zero)
        #expect(simd_distance(painting.white(in: [[0.5, 0.5, 0.5], [1, 1, 1]]), [0.24, 0.18, 0.12]) < 0.0001)
        #expect(RoomMoment.Screen(corners: [], light: 0.1, paper: nil, picture: nil).white(in: [.one]) == [0.1, 0.1, 0.1])
    }

    @Test func `a direction finds its place on the screen`() throws {
        // A screen 2 wide and 1 tall, 1.5 in front of the eye and a little to the right.
        let points: [SIMD3<Float>] = [[-0.5, 1.5, 0.4], [1.5, 1.5, 0.4], [1.5, 1.5, -0.6], [-0.5, 1.5, -0.6]]
        let corners = points.map { SIMD2(atan2($0.x, $0.y), asin(normalize($0).z)) }
        let places = try #require(RoomMoment.Screen(corners: corners, light: 1, paper: nil, picture: nil).places)
        func place(_ point: SIMD3<Float>) -> SIMD3<Float> { SIMD3(dot(point, places[0]), dot(point, places[1]), dot(point, places[2])) }
        for (point, wanted) in zip(points + [[0.5, 1.5, -0.1]], [[0, 0], [1, 0], [1, 1], [0, 1], [0.5, 0.5]] as [SIMD2<Float>]) {
            let found = place(point)
            #expect(found.z > 0 && simd_distance(SIMD2(found.x, found.y) / found.z, wanted) < 0.001)
        }
        #expect(place([0, -1, 0]).z < 0, "nothing shows behind the eye")
        #expect(RoomMoment.Screen(corners: [], light: 1, paper: nil, picture: nil).places == nil)
    }

    @Test func `every file of a moment is there, with a part that fits the picture`() throws {
        for folder in try RoomPictureTests.folders() {
            let scene = try RoomPictureTests.scene(in: folder)
            for moment in scene.moments ?? [] { check(moment, of: scene, in: folder) }
        }
    }

    private func check(_ moment: RoomMoment, of scene: RoomPicture.Scene, in folder: URL) {
        let kind = moment.name
        for file in [moment.glow, moment.screen?.picture].compactMap(\.self) + (moment.layers ?? []) {
            #expect(FileManager.default.fileExists(atPath: folder.appending(path: file).path))
        }
        #expect((moment.screen != nil) == (kind != .dinner && kind != .steam))
        if let screen = moment.screen {
            #expect(screen.places != nil)
            #expect(screen.paper == nil || screen.paper?.count == scene.lights.count)
        }
        #expect((moment.width ?? scene.width) % 2048 == 0)
        guard let box = moment.box else { return }
        #expect(moment.layers?.count == scene.lights.count && scene.lights.count <= 4)
        #expect(box.count == 4 && box[2] % 1024 == 0 && box[3] % 1024 == 0)
        #expect(box[0] + box[2] <= scene.width && box[1] + box[3] <= scene.width / 2)
    }
}
