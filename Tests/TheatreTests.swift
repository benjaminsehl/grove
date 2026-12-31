import Testing
@testable import Home

struct TheatreTests {
    private let off: [String: DeviceState] = [
        "theatre.receiver": .media(.power(false)), "theatre.streamer": .media(.power(false)),
    ]

    @Test func `starting works without a projector`() throws {
        var house = House.demo.setting(off)
        house.projector = nil
        let theatre = try #require(house.theatre)
        #expect(!theatre.isOn)
        #expect(theatre.reachableNames == ["Receiver", "Apple TV"])
        #expect(theatre.startCommands == [
            .setMedia("theatre.receiver", .power(true)), .setMedia("theatre.streamer", .power(true)),
        ])
    }

    @Test func `a projector starts and stops with the rest`() throws {
        var house = House.demo.setting(off)
        house.projector = Projector(id: "projector", state: .off)
        #expect(house.theatre?.reachableNames == ["Projector", "Receiver", "Apple TV"])
        #expect(house.theatre?.startCommands.first == .setProjector("projector", isOn: true))
        for command in try #require(house.theatre).startCommands { house = house.setting(command.expectedStates) }
        #expect(house.theatre?.isOn == true)
        #expect(house.theatre?.stopCommands == [
            .setProjector("projector", isOn: false),
            .setMedia("theatre.receiver", .power(false)), .setMedia("theatre.streamer", .power(false)),
        ])
    }

    @Test func `devices that don't answer are left out`() throws {
        var house = House.demo.setting(off)
        house.projector = Projector(id: "projector")
        let receiver = try #require(house.players.firstIndex { $0.kind == .receiver })
        house.players[receiver].state = .unreachable
        #expect(house.theatre?.reachableNames == ["Apple TV"])
        #expect(house.theatre?.startCommands == [.setMedia("theatre.streamer", .power(true))])
        #expect(house.offlineDevices.last == OfflineDevice(id: "projector", name: "Projector", place: "Theatre"))
    }

    @Test func `an idle Apple TV doesn't make the theatre look on, and is woken`() throws {
        var house = House.demo.setting(off)
        house = house.setting(["theatre.streamer": .media(.power(true))])
        let theatre = try #require(house.theatre)
        #expect(!theatre.isOn)
        #expect(theatre.startCommands.contains(.setMedia("theatre.streamer", .power(true))))
    }

    @Test func `starting never touches a light`() {
        var house = House.demo.setting(off)
        house.projector = Projector(id: "projector", state: .off)
        let touched = Set(house.theatre?.startCommands.flatMap(\.expectedStates.keys) ?? [])
        #expect(touched == ["projector", "theatre.receiver", "theatre.streamer"])
    }

    @Test func `a house without a receiver has no theatre`() {
        #expect(House(floors: [], scenes: []).theatre == nil)
    }

    @Test(arguments: zip(RemoteButton.allCases, ["up", "down", "left", "right", "select", "menu", "home", "skip_backward", "skip_forward"]))
    func `buttons go to the Apple TV's remote`(button: RemoteButton, name: String) {
        let call = HouseCommand.press(button, on: "remote.films", .appleTV).serviceCall
        #expect(call["domain"] == "remote")
        #expect(call["service"] == "send_command")
        #expect(call["service_data"] == .object(["command": .string(name)]))
        #expect(call["target"] == .object(["entity_id": .strings(["remote.films"])]))
    }

    @Test func `a JVC projector is found, followed and switched through its remote`() {
        let id = "remote.projector"
        let entity = Registry.Entity(
            entity_id: id, name: nil, original_name: nil, device_id: nil, area_id: nil, hidden_by: nil,
            entity_category: nil, platform: "jvc_projector"
        )
        let registry = Registry(floors: [], areas: [], devices: [], entities: [entity])
        let states = [id: EntityState(state: "on", attributes: [:])]
        let blueprint = HouseBlueprint(registry: registry, states: states)
        #expect(blueprint.entityIDs == [id])
        #expect(blueprint.house(from: states).projector == Projector(id: id, state: .on))
        #expect(blueprint.house(from: [:]).projector == Projector(id: id))
        #expect(HouseCommand.setProjector(id, isOn: false).serviceCall["service"] == "turn_off")
    }

    @Test(arguments: [("warming", "on", Projector.Change.warming), ("cooling", "off", .cooling), ("on", "on", nil), ("standby", "off", nil)])
    func `a projector says when its lamp is warming up or cooling down`(status: String, power: String, change: Projector.Change?) {
        let entities = [("remote.projector", nil), ("sensor.projector_status", "power")].map { id, key in
            Registry.Entity(
                entity_id: id, name: nil, original_name: nil, device_id: nil, area_id: nil, hidden_by: nil,
                entity_category: nil, platform: "jvc_projector", translation_key: key
            )
        }
        let states = [
            "remote.projector": EntityState(state: power, attributes: [:]),
            "sensor.projector_status": EntityState(state: status, attributes: [:]),
        ]
        let blueprint = HouseBlueprint(registry: Registry(floors: [], areas: [], devices: [], entities: entities), states: states)
        #expect(blueprint.entityIDs == ["remote.projector", "sensor.projector_status"])
        #expect(blueprint.house(from: states).projector == Projector(id: "remote.projector", state: power == "on" ? .on : .off, change: change))
    }

    @MainActor
    @Test func `one tap starts everything, and a projector that never answers doesn't stop the rest`() async throws {
        var house = House.demo.setting(off)
        house.projector = Projector(id: "projector", state: .off)
        let service = StubHouseService(.ignores, house: house)
        let store = HouseStore(service: service, responseTimeout: .milliseconds(50))
        Task { await store.run() }
        try await eventually { store.status == .live }
        store.start(try #require(store.house?.theatre))
        try await eventually { await service.commands.count == 3 }
        #expect(store.isSwitching("projector"))
        #expect(store.house?.theatre?.isOn == true)
        try await eventually { !store.isSwitching("projector") && store.notice != nil }
        try await eventually { store.house?.theatre?.isOn == false }
    }

    @MainActor
    @Test func `a remote that can't be reached says so`() async throws {
        let service = StubHouseService(.fails)
        let store = HouseStore(service: service)
        Task { await store.run() }
        try await eventually { store.status == .live }
        store.press(.home, on: try #require(store.house?.theatre?.streamer))
        try await eventually { store.notice == "The remote couldn’t be reached" }
        #expect(await service.commands == [.press(.home, on: "theatre.remote", .appleTV)])
    }

    @MainActor
    @Test func `starting chooses the Apple TV's input once the receiver is on`() async throws {
        let service = StubHouseService(.confirms, house: House.demo.setting(off))
        let store = HouseStore(service: service, responseTimeout: .milliseconds(200))
        Task { await store.run() }
        try await eventually { store.status == .live }
        store.start(try #require(store.house?.theatre))
        try await eventually { await service.commands.last == .setMedia("theatre.receiver", .source("Apple TV")) }
        #expect(await service.commands.count == 4)
        try await eventually { store.currentTheatreScene == .movie }
    }

    @Test func `music without a picture still leaves a way to start the projector`() throws {
        var house = House.demo
        house.projector = nil
        #expect(house.theatre?.isWithoutPicture == false)
        house.projector = Projector(id: "projector", state: .off)
        #expect(house.theatre?.isWithoutPicture == true)
        #expect(house.theatre?.startCommands.contains(.setProjector("projector", isOn: true)) == true)
        house.projector?.state = .on
        #expect(house.theatre?.isWithoutPicture == false)
    }

    @MainActor
    @Test func `a projector that is cooling down starts once it is done`() async throws {
        var house = House.demo.setting(off)
        house.projector = Projector(id: "projector", state: .off, change: .cooling)
        let service = StubHouseService(.confirms, house: house)
        let store = HouseStore(service: service, responseTimeout: .milliseconds(200))
        Task { await store.run() }
        try await eventually { store.status == .live }
        store.start(try #require(store.house?.theatre))
        try await eventually { store.currentTheatreScene == .movie }
        #expect(await !service.commands.contains(.setProjector("projector", isOn: true)))
        await service.report { $0.projector?.change = nil }
        try await eventually { await service.commands.last == .setProjector("projector", isOn: true) }
    }

    @MainActor
    @Test func `turning off takes back a start that waits for the lamp`() async throws {
        var house = House.demo.setting(off)
        house.projector = Projector(id: "projector", state: .off, change: .cooling)
        let service = StubHouseService(.confirms, house: house)
        let store = HouseStore(service: service, responseTimeout: .milliseconds(200))
        Task { await store.run() }
        try await eventually { store.status == .live }
        store.start(try #require(store.house?.theatre))
        try await eventually { store.currentTheatreScene == .movie }
        store.stop(try #require(store.house?.theatre))
        await service.report { $0.projector?.change = nil }
        try await eventually { store.house?.projector?.change == nil && store.starting.projectorTask != nil }
        await store.starting.projectorTask?.value
        #expect(await !service.commands.contains { if case .setProjector = $0 { true } else { false } })
    }
}
