import Testing
@testable import Home

/// Starting a film through the house's own script, when it has one.
@MainActor
struct MovieScriptTests {
    private static let script = "script.watch_a_movie"
    private let off: [String: DeviceState] = [
        "theatre.receiver": .media(.power(false)), "theatre.streamer": .media(.power(false)),
    ]
    private var house: House {
        var house = House.demo.setting(off)
        house.movieScript = MovieScript(id: Self.script)
        return house
    }

    @Test func `the script starts the theatre, and the app only opens the film's app`() async throws {
        let service = StubHouseService(.confirms, house: house)
        let store = try await liveStore(service)
        store.open(.netflix, on: try #require(store.house?.theatre?.streamer))
        try await eventually { await service.commands == [.run(Self.script)] }
        #expect(store.startingScreen?.id == "theatre.streamer")
        await service.report(.setMedia("theatre.receiver", .power(true)))
        await service.report(.setMedia("theatre.streamer", .power(true)))
        try await eventually { store.starting.scene == nil }
        #expect(await service.commands == [.run(Self.script), .open(app: "Netflix", on: "theatre.streamer")])
    }

    @Test func `the next app doesn't run it again`() async throws {
        let on = house.setting([
            "theatre.receiver": .media(.power(true)), "theatre.streamer": .media(.power(true)),
        ]).setting(["theatre.receiver": .media(.source("Apple TV"))])
        let service = StubHouseService(.confirms, house: on)
        let store = try await liveStore(service)
        store.open(.plex, on: try #require(store.house?.theatre?.streamer))
        try await eventually { store.starting.scene == nil }
        #expect(await !service.commands.contains(.run(Self.script)))
        #expect(await service.commands.last == .open(app: "Plex", on: "theatre.streamer"))
    }

    @Test func `turning off stops the script first`() async throws {
        var running = house.setting(["theatre.receiver": .media(.power(true))])
        running.movieScript?.isRunning = true
        let service = StubHouseService(.confirms, house: running)
        let store = try await liveStore(service)
        #expect(store.startingScreen?.id == "theatre.streamer")
        store.stop(try #require(store.house?.theatre))
        try await eventually { await service.commands.count == 2 }
        #expect(await service.commands == [.stopScript(Self.script), .setMedia("theatre.receiver", .power(false))])
    }

    @Test func `it is found, and followed while it runs`() {
        let registry = Registry(floors: [], areas: [], devices: [], entities: [])
        let states = [Self.script: EntityState(state: "on", attributes: [:])]
        let blueprint = HouseBlueprint(registry: registry, states: states)
        #expect(blueprint.entityIDs == [Self.script])
        #expect(blueprint.house(from: states).movieScript == MovieScript(id: Self.script, isRunning: true))
        #expect(HouseBlueprint(registry: registry, states: [:]).house(from: [:]).movieScript == nil)
        #expect(HouseCommand.stopScript(Self.script).serviceCall["service"] == "turn_off")
    }

    private func liveStore(_ service: StubHouseService) async throws -> HouseStore {
        let store = HouseStore(service: service, responseTimeout: .milliseconds(50))
        Task { await store.run() }
        try await eventually { store.status == .live }
        return store
    }
}
