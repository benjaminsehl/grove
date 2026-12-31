import Foundation
import Testing
@testable import Home

/// The house's own scenes are known by their id, so the family can call them anything.
struct EverydaySceneTests {
    @Test func `everyday scenes keep their place whatever they are called`() {
        #expect(everyday(["scene.bedtime": "Go to Bed", "script.leave_home": "Head Out", "scene.i_m_home": "Come Home"])
            == ["scene.i_m_home", "script.leave_home", "scene.bedtime"])
    }

    @Test func `everyday scenes are found in rooms too`() throws {
        var house = House.demo
        let bedtime = try #require(house.scenes.first { $0.id == "bedtime" })
        house.scenes.removeAll { $0.id == "bedtime" }
        house.floors[0].rooms[0].scenes = [bedtime]
        #expect(house.everydayScenes.map(\.id) == ["arrive", "leave", "bedtime"])
    }

    @Test func `the children's Bedtime isn't taken for the older scene with that name`() {
        var house = House.demo
        house.scenes = [HouseScene(id: "script.put_kids_to_bed", name: "Bedtime"), HouseScene(id: "script.go_to_bed", name: "Sleep")]
        #expect(house.scene(for: .bedtime)?.name == "Sleep")
        #expect(house.scene("scene.bedtime")?.name == "Sleep")
        #expect(house.scene(for: .kidsBedtime)?.name == "Bedtime")
    }

    @Test func `a name alone doesn't make a scene an everyday one`() {
        #expect(everyday(["scene.bunk_room_nightlight": "Bedtime"]).isEmpty)
    }

    @Test func `a script takes over from the older scene for the same thing`() {
        #expect(everyday(["scene.bedtime": "Bedtime", "script.go_to_bed": "Go to Bed"]) == ["script.go_to_bed"])
    }

    @Test(arguments: [
        ("scene.i_m_home", "house.fill"), ("script.leave_home", "figure.walk.departure"), ("scene.bedtime", "moon.zzz.fill"),
        ("script.put_kids_to_bed", "bed.double.fill"), ("script.watch_a_movie", "film.fill"), ("scene.workout_mode", "dumbbell.fill"),
        ("script.have_dinner", "fork.knife"), ("script.get_ready_for_work", "briefcase.fill"),
    ])
    func `a scene keeps its symbol whatever it is called`(id: String, symbol: String) {
        #expect(HouseScene(id: id, name: "Something").symbol == symbol)
    }

    @Test func `other scenes still get a symbol from their name`() {
        #expect(HouseScene(id: "scene.focus_mode", name: "Focus").symbol == "scope")
    }

    @Test func `the scripts for everyday things count as scenes, and other scripts don't`() {
        #expect(HouseBlueprint.sceneScripts.contains("script.have_dinner"))
        #expect(!HouseBlueprint.sceneScripts.contains("script.den_helper"))
    }

    @Test func `only the newest scene for the same thing is listed, even when the older one has a room`() {
        let registry = Registry(
            floors: [.init(floor_id: "ground", name: "Ground", level: 0)],
            areas: [.init(area_id: "den", name: "Den", floor_id: "ground")],
            devices: [],
            entities: [
                Fixtures.entity("scene.bedtime", name: "Bedtime", area: "den"),
                Fixtures.entity("scene.focus_mode", name: "Focus"),
                Fixtures.entity("scene.i_m_home", name: "I'm Home"),
                Fixtures.entity("script.go_to_bed", name: "Go to Bed"),
                Fixtures.entity("script.come_home", name: "Come Home", hidden: "user"),
            ]
        )
        let states = Dictionary(uniqueKeysWithValues: registry.entities.map {
            ($0.entity_id, EntityState(state: "off", attributes: [:]))
        })
        let house = HouseBlueprint(registry: registry, states: states).house(from: states)
        #expect(Set(house.allScenes.map(\.id)) == ["scene.focus_mode", "scene.i_m_home", "script.go_to_bed"])
    }

    @Test func `a widget set up with the older scene uses the newer one`() {
        var house = House.demo
        house.scenes = [HouseScene(id: "script.go_to_bed", name: "Go to Bed")]
        #expect(house.tiles(rooms: [], scenes: ["scene.bedtime"], limit: 4).map(\.id) == ["scene.script.go_to_bed"])
        #expect(house.scene("scene.focus_mode") == nil)
    }

    @Test(arguments: [
        (4, EverydayScene.dinner), (5, .work), (11, .work), (12, .leave), (15, .leave), (16, .dinner), (23, .dinner),
    ])
    func `the time of day decides which scenes come first`(hour: Int, first: EverydayScene) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: hour)))
        let order = EverydayScene.order(at: date, calendar: calendar)
        #expect(order.first == first)
        #expect(order.count == 8 && Set(order).count == 8)
    }

    @Test func `the house offers the scenes it has, in the order of the moment`() {
        var house = House.demo
        house.scenes.removeAll { $0.use == .dinner }
        let order = EverydayScene.order(at: .now).filter { $0 != .dinner }
        #expect(house.everydayScenes(at: .now).compactMap(\.use) == order)
    }

    @Test func `a script that is still going says so, and a scene has nothing to say`() {
        let scene = HouseScene(id: "script.watch_a_movie", name: "Watch a Movie")
        #expect(scene.reading(EntityState(state: "on", attributes: [:])).isRunning == true)
        #expect(scene.reading(EntityState(state: "off", attributes: [:])).isRunning == false)
        #expect(HouseScene(id: "scene.bedtime", name: "Bedtime").reading(EntityState(state: "unknown", attributes: [:])).isRunning == nil)
    }

    @Test func `a scene that is starting says that instead of when it last ran`() {
        let scene = HouseScene(id: "a", name: "A", lastRun: .now, isRunning: true)
        #expect(scene.lastRunText(at: .now) == "Starting…")
    }

    @Test @MainActor func `a scene that is still starting isn't asked again`() async throws {
        let service = StubHouseService(.ignores)
        let store = HouseStore(service: service, responseTimeout: .milliseconds(50))
        store.run(HouseScene(id: "script.watch_a_movie", name: "Watch a Movie", isRunning: true))
        store.run(HouseScene(id: "script.go_to_bed", name: "Go to Bed", isRunning: false))
        try await Task.sleep(for: .milliseconds(100))
        #expect(await service.commands == [.run("script.go_to_bed")])
    }

    private func everyday(_ names: [HouseScene.ID: String]) -> [HouseScene.ID] {
        var house = House.demo
        for floor in house.floors.indices {
            for room in house.floors[floor].rooms.indices { house.floors[floor].rooms[room].scenes = [] }
        }
        house.scenes = names.sorted { $0.key < $1.key }.map { HouseScene(id: $0.key, name: $0.value) }
        return house.everydayScenes.map(\.id)
    }
}
