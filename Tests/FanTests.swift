import Testing
@testable import Home

struct FanBlueprintTests {
    let blueprint = HouseBlueprint(registry: Fixtures.registry, states: Fixtures.states)
    var house: House { blueprint.house(from: Fixtures.states) }

    @Test func `a fan brings its heater and sensors along, and the heater is not listed twice`() {
        #expect(house.room("loft")?.fans == [
            Fan(
                id: "fan.loft_fan", name: "Fan", state: .on, speed: 0.6, speedStep: 0.1,
                presets: ["Auto", "Normal"], preset: "Normal",
                heater: Climate(
                    id: "climate.loft_fan", name: "Loft", kind: .fan, range: 1...37, current: 21,
                    setting: ClimateSetting(mode: .cool, coolTo: 10)
                ),
                dust: 3, filterLeft: 0.49
            ),
        ])
        #expect(!house.climate.contains { $0.id == "climate.loft_fan" })
    }

    @Test func `the app follows everything a fan needs`() {
        #expect(Set(blueprint.entityIDs).isSuperset(of: [
            "fan.loft_fan", "climate.loft_fan", "sensor.loft_fan_pm_2_5", "sensor.loft_fan_filter_life", "fan.bath_fan",
        ]))
    }

    @Test func `a fan that only turns on and off has nothing else to set`() {
        let fan = house.room("bath")?.fans.first
        #expect(fan == Fan(id: "fan.bath_fan", name: "Fan", state: .off))
        #expect(fan?.hasSettings == false)
    }

    @Test func `a purifier that doesn't answer is offline, and keeps its name`() {
        #expect(house.room("den")?.fans == [Fan(id: "fan.den_purifier", name: "Purifier")])
        #expect(house.offlineDevices.contains(OfflineDevice(id: "fan.den_purifier", name: "Purifier", place: "Den")))
    }

    @Test func `sensors without a number leave the reading out`() {
        var states = Fixtures.states
        states["sensor.loft_fan_pm_2_5"]?.state = "unknown"
        states["sensor.loft_fan_filter_life"] = nil
        let fan = blueprint.house(from: states).room("loft")?.fans.first
        #expect(fan?.isOn == true)
        #expect(fan?.dust == nil)
        #expect(fan?.filterLeft == nil)
    }

    @Test func `speeds and presets turn the fan on too`() {
        let speed = HouseCommand.setFan("f", .speed(0.6)).serviceCall
        #expect(speed["domain"] == "fan")
        #expect(speed["service"] == "turn_on")
        #expect(speed["service_data"] == .object(["percentage": .number(60)]))
        #expect(HouseCommand.setFan("f", .speed(2.0 / 3)).serviceCall["service_data"] == .object(["percentage": .number(66)]))
        #expect(HouseCommand.setFan("f", .preset("night")).serviceCall["service_data"] == .object(["preset_mode": "night"]))
        #expect(HouseCommand.setFan("f", .power(false)).serviceCall["service"] == "turn_off")
    }
}

@MainActor
struct FanStoreTests {
    @Test func `a slider picks a speed the fan has, and ends at off`() async throws {
        let service = StubHouseService(.confirms)
        try await withStore(service) { store in
            store.setSpeed(of: try fan("gym.fan", in: store), to: 0.83)
            try await eventually { await service.commands.last == .setFan("gym.fan", .speed(0.8)) }
            store.setSpeed(of: try fan("gym.fan", in: store), to: 0.02)
            try await eventually { await service.commands.last == .setFan("gym.fan", .speed(0.1)) }
            store.setSpeed(of: try fan("gym.fan", in: store), to: 0)
            try await eventually { await service.commands.last == .setFan("gym.fan", .power(false)) }
            try await eventually { try !fan("gym.fan", in: store).isOn && !store.isPending("gym.fan") }
        }
    }

    @Test func `a preset shows at once, and springs back when the fan never answers`() async throws {
        try await withStore(StubHouseService(.ignores)) { store in
            let change = Task { await store.perform(.setFan("bedroom.purifier", .preset("auto"))) }
            try await eventually { try fan("bedroom.purifier", in: store).preset == "auto" }
            await change.value
            #expect(try fan("bedroom.purifier", in: store).preset == "night")
            #expect(store.notice == "Purifier didn’t respond")
        }
    }

    @Test func `the heat inside a fan can be turned on and set`() async throws {
        let service = StubHouseService(.confirms)
        try await withStore(service) { store in
            store.setMode(.heat, of: try #require(try fan("gym.fan", in: store).heater))
            try await eventually { try fan("gym.fan", in: store).heater?.setting?.mode == .heat }
            store.setTemperature(of: "gym.fan.heat", warmTo: 24)
            try await eventually { try fan("gym.fan", in: store).heater?.setting?.warmTo == 24 }
            try await eventually { !store.isPending("gym.fan.heat") }
        }
    }

    @Test func `the status says how the fan runs`() {
        #expect(Fan(id: "f", name: "Fan").status == "Offline")
        #expect(Fan(id: "f", name: "Fan", state: .on).status == "On")
        #expect(Fan(id: "f", name: "Fan", state: .on, speed: 0.6, preset: "Normal").status == "60%")
        #expect(Fan(id: "f", name: "Fan", state: .on, speed: 0.2, preset: "night").status == "Night, 20%")
    }

    private func fan(_ id: Fan.ID, in store: HouseStore) throws -> Fan {
        try #require(store.house?.fans.first { $0.id == id })
    }

    private func withStore(_ service: StubHouseService, _ test: (HouseStore) async throws -> Void) async throws {
        let store = HouseStore(service: service, responseTimeout: .milliseconds(50))
        let following = Task { await store.run() }
        defer { following.cancel() }
        try await eventually { store.status == .live }
        try await test(store)
    }
}
