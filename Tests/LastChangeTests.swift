import Foundation
import Testing
@testable import Home

/// When scenes last ran, and since when a door has been the way it is.
struct LastChangeTests {
    private let blueprint = HouseBlueprint(registry: Fixtures.registry, states: Fixtures.states)
    private let evening = Date(timeIntervalSince1970: 1_769_884_200)

    @Test func `a scene says when it last ran in its state, and a script in an attribute`() {
        let house = house([
            "scene.bedtime": EntityState(state: "2026-01-31T18:30:00+00:00", attributes: [:]),
            "scene.den_movie": EntityState(state: "2026-01-31T18:30:00.500000+00:00", attributes: [:]),
            "script.leave_home": EntityState(state: "off", attributes: ["last_triggered": "2026-01-31T18:30:00+00:00"]),
        ])
        #expect(house.scenes.map(\.lastRun) == [evening, evening])
        #expect(house.room("den")?.scenes.map(\.lastRun) == [evening + 0.5])
    }

    @Test func `a scene that never ran says nothing`() {
        let house = house(["script.leave_home": EntityState(state: "off", attributes: ["last_triggered": .null])])
        #expect(house.allScenes.map(\.lastRun) == [nil, nil, nil])
    }

    @Test func `the app follows its scenes, so a new run shows by itself`() {
        #expect(Set(blueprint.entityIDs).isSuperset(of: ["scene.bedtime", "scene.den_movie", "script.leave_home"]))
    }

    @Test(arguments: ["locked", "unlocked", "jammed"])
    func `a door that stands still says since when`(state: String) {
        let house = house(["lock.shed": EntityState(state: state, attributes: [:], lastChanged: evening)])
        #expect(house.doors.map(\.since) == [evening])
    }

    @Test(arguments: ["locking", "unlocking", "unavailable"])
    func `a door that is moving or offline does not`(state: String) {
        let house = house(["lock.shed": EntityState(state: state, attributes: [:], lastChanged: evening)])
        #expect(house.doors.map(\.since) == [nil])
    }

    @Test func `the old time goes as soon as the door is asked to change`() {
        var house = House.demo
        house.doors[0].since = evening
        #expect(house.setting(["hall.door": .door(.locked)]).doors[0].since == evening)
        #expect(house.setting(["hall.door": .door(.unlocked)]).doors[0].since == nil)
    }

    @Test func `a house saved before these times were kept still opens`() throws {
        let scene = try JSONDecoder().decode(HouseScene.self, from: Data(#"{"id": "a", "name": "A"}"#.utf8))
        #expect(scene == HouseScene(id: "a", name: "A"))
    }

    @Test func `times get shorter the longer ago they are`() throws {
        let calendar = Calendar.current
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 14, hour: 20)))
        func scene(_ secondsAgo: Double) -> String? {
            HouseScene(id: "a", name: "A", lastRun: now - secondsAgo).lastRunText(at: now)
        }
        func door(_ secondsAgo: Double) -> String? {
            Door(id: "a", name: "A", state: .locked, since: now - secondsAgo).sinceText(at: now)
        }
        func time(_ secondsAgo: Double) -> String { (now - secondsAgo).formatted(date: .omitted, time: .shortened) }

        #expect(scene(59) == "Set just now")
        #expect(door(59) == "Just now")
        // The server's clock can be a little ahead of the phone's.
        #expect(scene(-5) == "Set just now")
        #expect(scene(3600) == "Set \(time(3600))")
        #expect(door(3600) == "Since \(time(3600))")
        #expect(scene(86400) == "Set yesterday, \(time(86400))")
        #expect(door(86400) == "Since yesterday, \(time(86400))")
        let lastWeek = (now - 7 * 86400).formatted(.dateTime.month(.abbreviated).day())
        #expect(scene(7 * 86400) == "Set \(lastWeek)")
        #expect(door(7 * 86400) == "Since \(lastWeek)")
        #expect(HouseScene(id: "a", name: "A").lastRunText(at: now) == nil)
    }

    @Test func `the demo house keeps its own times`() async throws {
        let service = DemoHouseService()
        let start = Date.now
        try await service.perform(.run("movie"))
        try await service.perform(.unlock("hall.door"))
        var houses = service.houses().makeAsyncIterator()
        let house = try #require(try await houses.next())
        #expect(try #require(house.room("living")?.scenes.first?.lastRun) >= start)
        #expect(try #require(house.doors.first?.since) >= start)
        #expect(house.scenes == House.demo.scenes)
    }

    private func house(_ changes: [String: EntityState]) -> House {
        blueprint.house(from: Fixtures.states.merging(changes) { $1 })
    }
}
