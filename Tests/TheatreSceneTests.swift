import Testing
@testable import Home

struct TheatreSceneTests {
    private let off: [String: DeviceState] = [
        "theatre.receiver": .media(.power(false)), "theatre.streamer": .media(.power(false)),
    ]

    @Test func `each scene starts with a good guess, until it is saved`() throws {
        let scenes = House.demo.theatreScenes(saved: [])
        #expect(scenes.map(\.source) == ["Apple TV", "Xbox", "HEOS Music"])
        #expect(scenes.first?.lights == ["theatre.ceiling": 0, "theatre.sconces": 0.1])
        var xbox = try #require(scenes.first { $0.kind == .xbox })
        xbox.lights = [:]
        #expect(House.demo.theatreScenes(saved: [xbox])[1] == xbox)
    }

    @Test func `only the Apple TV scene wakes the Apple TV`() throws {
        let theatre = try #require(House.demo.setting(off).theatre)
        #expect(theatre.startCommands(withStreamer: false, console: false, projector: false) == [.setMedia("theatre.receiver", .power(true))])
    }

    @Test func `switching turns off only what the next use doesn't need`() throws {
        var house = House.demo
        house.projector = Projector(id: "projector", state: .on)
        let theatre = try #require(house.theatre)
        let scenes = house.theatreScenes(saved: [])
        let left = scenes.map { theatre.commands(leavingOnlyWhatIsFor: $0) }
        #expect(left == [
            [], [.setMedia("theatre.streamer", .power(false))],
            [.setProjector("projector", isOn: false), .setMedia("theatre.streamer", .power(false))],
        ])
    }

    @Test func `lights go off together or to their own level, and others are left alone`() throws {
        var scene = try #require(House.demo.theatreScenes(saved: []).first)
        #expect(House.demo.lightCommands(for: scene) == [
            .turnOff(["theatre.ceiling"]), .dim(["theatre.sconces"], to: 0.1),
        ])
        scene.lights = ["theatre.sconces": 0.4, "kitchen.pendants": 0]
        #expect(House.demo.lightCommands(for: scene) == [.dim(["theatre.sconces"], to: 0.4)])
    }

    @Test func `remembering lights names no target, which Home Assistant would refuse`() {
        let call = HouseCommand.rememberLights(["light.a"]).serviceCall
        #expect(call["service"] == "create")
        #expect(call["target"] == nil)
        #expect(HouseCommand.setMedia("a", .source("Xbox")).serviceCall["service_data"] == .object(["source": "Xbox"]))
    }

    @MainActor
    @Test func `the input comes after the receiver is on, and the lights come back at the end`() async throws {
        let service = StubHouseService(.confirms, house: House.demo.setting(off))
        let store = try await liveStore(service)
        let xbox = try #require(store.theatreScenes.first { $0.kind == .xbox })
        store.start(xbox, in: try #require(store.house?.theatre))
        #expect(store.currentTheatreScene == .xbox)
        try await eventually { store.starting.scene == nil }
        let commands = await service.commands
        #expect(commands.first == .rememberLights(["theatre.ceiling", "theatre.sconces"]))
        #expect(commands.last == .setMedia("theatre.receiver", .source("Xbox")))
        #expect(commands.contains(.setMedia("theatre.receiver", .power(true))))
        #expect(!commands.contains(.setMedia("theatre.streamer", .power(true))))

        try await eventually { store.currentTheatreScene == .xbox }
        store.stop(try #require(store.house?.theatre))
        try await eventually { await service.commands.suffix(2) == [.restoreLights, .forgetLights] }
    }

    @MainActor
    @Test func `after a film, Home Assistant brings the lights back and the app doesn't`() async throws {
        let service = StubHouseService(.confirms, house: House.demo.setting(off))
        let store = try await liveStore(service)
        store.start(try #require(store.theatreScenes.first), in: try #require(store.house?.theatre))
        try await eventually { store.starting.scene == nil }
        try await eventually { store.currentTheatreScene == .movie }
        store.stop(try #require(store.house?.theatre))
        try await eventually { store.house?.theatre?.isOn == false }
        let commands = await service.commands
        #expect(!commands.contains(.restoreLights))
        #expect(!commands.contains { if case .rememberLights = $0 { true } else { false } })
    }

    @MainActor
    @Test func `another scene takes over from one that is still starting`() async throws {
        let service = StubHouseService(.ignores, house: House.demo.setting(off))
        let store = try await liveStore(service)
        let theatre = try #require(store.house?.theatre)
        store.start(try #require(store.theatreScenes.first { $0.kind == .movie }), in: theatre)
        store.start(try #require(store.theatreScenes.first { $0.kind == .music }), in: theatre)
        #expect(store.starting.scene == .music)
        try await eventually { store.starting.scene == nil }
        // The receiver never came on, so there was no input to choose.
        #expect(await !service.commands.contains { if case .setMedia(_, .source) = $0 { true } else { false } })
    }

    @MainActor
    private func liveStore(_ service: StubHouseService) async throws -> HouseStore {
        let store = HouseStore(service: service, responseTimeout: .milliseconds(50))
        Task { await store.run() }
        try await eventually { store.status == .live }
        return store
    }
}
