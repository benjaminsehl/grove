import Foundation
import Testing
@testable import Home

/// A car the way the Tesla integration lists it: next to what it reports, it has locks, a heater and a seat sensor
/// that look like the house's own.
struct CarTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test func `its locks, heater and seat sensor are not the house's`() {
        let blueprint = HouseBlueprint(registry: Self.registry, states: Self.states)
        let house = blueprint.house(from: Self.states)
        #expect(house.doors.map(\.id) == ["lock.shed"])
        #expect(house.climate.isEmpty)
        #expect(house.players.isEmpty)
        #expect(blueprint.presenceSensors == ["binary_sensor.den_presence"])
        #expect(house.isSomeoneSeen == false)
        #expect(!blueprint.entityIDs.contains("lock.wagon_cable"))
    }

    @Test func `it says how it is, even for sensors listed as diagnostic`() throws {
        let car = try #require(self.car())
        #expect(car.name == "Wagon")
        #expect(car.battery == 0.62)
        #expect(car.range == 356.08)
        #expect(car.charging == .unplugged)
        #expect(car.isLocked == true)
        #expect(car.isHome)
        #expect(car.isInUse)
        #expect(car.openParts == [.door, .trunk])
        #expect(car.asleepSince == nil)
    }

    @Test func `a renamed entity is still found`() {
        #expect(HouseBlueprint(registry: Self.registry, states: Self.states).entityIDs.contains("sensor.renamed_by_hand"))
    }

    @Test func `only a cable at home proves that it is in the garage`() {
        var car = Car(id: "car", name: "Car", isHome: true)
        for (charging, isInside) in [
            (Car.Charging?.none, false), (.unplugged, false), (.charging, true), (.full, true), (.waiting, true), (.noPower, true),
        ] {
            car.charging = charging
            #expect(car.isInGarage == isInside)
        }
        car.isHome = false
        #expect(!car.isInGarage)
    }

    @Test func `away from home it is only not at home`() throws {
        let car = try #require(car(["device_tracker.wagon": "Work"]))
        #expect(!car.isHome)
    }

    @Test func `before it has woken up once, it knows nothing and complains about nothing`() throws {
        let car = try #require(car(Self.states.mapValues { _ in "unavailable" }))
        #expect(car.trouble == nil)
        #expect(car.charge(at: now) == "No news until it wakes up")
        #expect(car.condition(at: now) == nil)
    }

    /// Home Assistant shows a trunk that it knows nothing about as open. The doors say whether it has read the car.
    @Test func `an open trunk only counts once the car has been read`() throws {
        let unread = ["binary_sensor.wagon_status": "off", "binary_sensor.wagon_present": "unknown", "lock.wagon": "unknown"]
        var car = try #require(self.car(unread.merging(["binary_sensor.wagon_front_door": "unknown"]) { $1 }))
        #expect(car.openParts.isEmpty)
        #expect(car.trouble == nil)
        // Locking it from here says nothing about the trunk.
        car = try #require(self.car(["binary_sensor.wagon_front_door": "unknown", "lock.wagon": "locked"]))
        #expect(car.openParts.isEmpty)
        // It fell asleep with its trunk open.
        car = try #require(self.car([
            "binary_sensor.wagon_status": "off", "binary_sensor.wagon_front_door": "off", "binary_sensor.wagon_present": "off",
        ]))
        #expect(car.openParts == [.trunk])
        #expect(car.trouble == .open([.trunk]))
    }

    @Test func `asleep, it leaves out the temperature`() {
        var car = parked()
        #expect(car.condition(at: now) == "Locked, 8° inside")
        car.asleepSince = now - 10
        #expect(car.condition(at: now) == "Locked, asleep since just now")
    }

    @Test func `it needs someone when it is low and unplugged, open, or gets no power`() {
        #expect(parked().trouble == nil)
        #expect(parked(battery: 0.29).troubleText == "at 29%, not plugged in")
        #expect(parked(battery: 0.29, .charging).trouble == nil)
        #expect(parked(battery: 0.3).trouble == nil)
        #expect(parked(.noPower).trouble == .noPower)
        #expect(parked(open: [.window]).troubleText == "window open")
        #expect(parked(open: [.door, .trunk]).trouble == .open([.door, .trunk]))
    }

    @Test func `away or with someone in it, nothing is wrong`() {
        var car = parked(battery: 0.1, open: [.door])
        car.isInUse = true
        #expect(car.trouble == nil)
        car.isInUse = false
        car.isHome = false
        #expect(car.trouble == nil)
    }

    @Test func `the charge says what the plug is doing`() {
        #expect(parked().charge(at: now) == "62%, 356 km, not plugged in")
        #expect(parked(.waiting).charge(at: now) == "62%, 356 km, plugged in")
        #expect(parked(.charging).charge(at: now) == "62%, 356 km, charging")
        var car = parked(.charging)
        car.fullAt = now + 3600
        #expect(car.charge(at: now).contains("full at"))
    }

    @Test func `it offers what it has, and never driving without a key or the garage`() throws {
        let car = try #require(self.car())
        #expect(car.controls == [
            .lock: "lock.wagon", .climate: "climate.wagon", .temperature: "climate.wagon", .charging: "switch.wagon_charge",
            .limit: "number.wagon_limit", .trunk: "cover.wagon_trunk", .windows: "cover.wagon_windows", .horn: "button.wagon_honk",
        ])
        #expect(car.command(for: .defrost(true)) == nil)
        let blueprint = HouseBlueprint(registry: Self.registry, states: Self.states)
        #expect(!blueprint.entityIDs.contains("button.wagon_keyless"))
        #expect(!blueprint.entityIDs.contains("button.wagon_homelink"))
    }

    @Test func `it says how its controls are set`() throws {
        let car = try #require(self.car(["climate.wagon": "heat_cool"]))
        #expect(car.limit == 0.8)
        #expect(car.isClimateOn == true)
        #expect(car.isDefrosting == nil)
        #expect(try #require(self.car()).isClimateOn == false)
    }

    @Test func `the switch knows sooner than the sensor whether it charges`() throws {
        func charging(_ sensor: String, _ isOn: String) -> Car.Charging? {
            car(["sensor.wagon_charging": sensor, "switch.wagon_charge": isOn])?.charging
        }
        #expect(charging("charging", "on") == .charging)
        #expect(charging("charging", "off") == .waiting)
        #expect(charging("stopped", "on") == .charging)
        #expect(charging("complete", "off") == .full)
        #expect(charging("disconnected", "off") == .unplugged)
    }

    @Test func `each change becomes the right call`() {
        func call(_ change: CarChange) -> [JSONValue?] {
            let call = HouseCommand.setCar("car", change, through: "x.y").serviceCall
            return [call["domain"], call["service"], call["service_data"]]
        }
        let nothing = JSONValue.object([:])
        #expect(call(.locked(false)) == ["lock", "unlock", nothing])
        #expect(call(.climate(true)) == ["climate", "turn_on", nothing])
        #expect(call(.temperature(21.5)) == ["climate", "set_temperature", .object(["temperature": .number(21.5)])])
        #expect(call(.defrost(false)) == ["switch", "turn_off", nothing])
        #expect(call(.limit(0.85)) == ["number", "set_value", .object(["value": .number(85)])])
        #expect(call(.trunk(isOpen: false)) == ["cover", "close_cover", nothing])
        #expect(call(.openFrunk) == ["cover", "open_cover", nothing])
        #expect(call(.honk) == ["button", "press", nothing])
        #expect(HouseCommand.readCar(through: "lock.x").serviceCall["service"] == "update_entity")
    }

    @Test func `its page adds only the most pressing thing in words`() throws {
        var car = parked(.charging)
        #expect(car.note(at: now, isWaking: false) == nil)
        car.fullAt = now + 3600
        #expect(try #require(car.note(at: now, isWaking: false)).hasPrefix("Full at"))
        car.asleepSince = now
        #expect(car.note(at: now, isWaking: false) == "Asleep since just now")
        car.charging = .noPower
        #expect(car.note(at: now, isWaking: false) == "No power")
        car.openParts = [.door]
        #expect(car.note(at: now, isWaking: false) == "Door open")
        #expect(car.note(at: now, isWaking: true) == "Waking up")
    }

    @Test func `the cabin says what the climate does`() {
        var car = parked()
        #expect(car.cabin == "8° inside")
        car.target = 21
        car.isClimateOn = true
        #expect(car.cabin == "Warming to 21°, 8° inside")
        car.inside = 30
        #expect(car.cabin == "Cooling to 21°, 30° inside")
        car.inside = 21.4
        #expect(car.cabin == "Holding 21°")
    }

    @Test func `a house saved before there was a car still opens`() throws {
        var house = House.demo
        house.car = nil
        let saved = try JSONEncoder().encode(house)
        #expect(!String(decoding: saved, as: UTF8.self).contains("\"car\""))
        #expect(try JSONDecoder().decode(House.self, from: saved).car == nil)
    }

    private func parked(battery: Double = 0.62, _ charging: Car.Charging = .unplugged, open: [Car.Part] = []) -> Car {
        Car(
            id: "car", name: "Car", battery: battery, range: 356, charging: charging, isLocked: true, inside: 8,
            openParts: open, isHome: true
        )
    }

    private func car(_ changes: [String: String] = [:]) -> Car? {
        let states = Self.states.merging(changes.mapValues { EntityState(state: $0, attributes: [:]) }) { $1 }
        return HouseBlueprint(registry: Self.registry, states: states).house(from: states).car
    }

    private static let registry = Registry(
        floors: [.init(floor_id: "ground", name: "Ground", level: 0)],
        areas: [.init(area_id: "garage", name: "Garage", floor_id: "ground")],
        devices: [.init(id: "wagon", name: "Wagon", name_by_user: nil, area_id: "garage")],
        entities: [
            Fixtures.entity("lock.shed", name: "Shed Door", area: "garage"),
            Fixtures.entity("binary_sensor.den_presence", name: "Den Presence", area: "garage"),
            entity("sensor.renamed_by_hand", "charge_state_battery_level"),
            entity("sensor.wagon_range", "charge_state_battery_range"),
            entity("number.wagon_limit", "charge_state_charge_limit_soc"),
            entity("button.wagon_honk", "honk"),
            entity("button.wagon_keyless", "enable_keyless_driving"),
            entity("button.wagon_homelink", "homelink"),
            // Switched off in Home Assistant, so it has no state.
            entity("switch.wagon_defrost", "climate_state_defrost_mode"),
            entity("sensor.wagon_charging", "charge_state_charging_state"),
            entity("switch.wagon_charge", "charge_state_charging_state"),
            entity("binary_sensor.wagon_status", "state"),
            entity("binary_sensor.wagon_present", "vehicle_state_is_user_present"),
            entity("binary_sensor.wagon_front_door", "vehicle_state_df", category: "diagnostic"),
            entity("cover.wagon_windows", "windows"),
            entity("cover.wagon_trunk", "vehicle_state_rt"),
            entity("cover.wagon_port", "charge_state_charge_port_door_open"),
            entity("device_tracker.wagon", "location", category: "diagnostic"),
            entity("lock.wagon", "vehicle_state_locked"),
            entity("lock.wagon_cable", "charge_state_charge_port_latch"),
            entity("climate.wagon", "driver_temp"),
            entity("media_player.wagon", "media"),
        ]
    )

    private static let states: [String: EntityState] = [
        "lock.shed": "locked", "binary_sensor.den_presence": "off", "sensor.renamed_by_hand": "62",
        "sensor.wagon_range": "356.08", "sensor.wagon_charging": "disconnected", "switch.wagon_charge": "off",
        "binary_sensor.wagon_status": "on", "binary_sensor.wagon_present": "on", "binary_sensor.wagon_front_door": "on",
        "cover.wagon_windows": "closed", "cover.wagon_trunk": "open", "cover.wagon_port": "open",
        "device_tracker.wagon": "home", "lock.wagon": "locked", "lock.wagon_cable": "unlocked", "climate.wagon": "off",
        "media_player.wagon": "paused", "number.wagon_limit": "80", "button.wagon_honk": "unknown",
        "button.wagon_keyless": "unknown", "button.wagon_homelink": "unknown",
    ].reduce(into: [:]) { states, entry in
        let kinds = ["binary_sensor.den_presence": "presence", "binary_sensor.wagon_present": "presence"]
        states[entry.key] = EntityState(state: entry.value, attributes: kinds[entry.key].map { ["device_class": .string($0)] } ?? [:])
    }

    private static func entity(_ id: String, _ key: String, category: String? = nil) -> Registry.Entity {
        .init(
            entity_id: id, name: nil, original_name: "Part", device_id: "wagon", area_id: nil, hidden_by: nil,
            entity_category: category, platform: "tesla_fleet", translation_key: key
        )
    }
}

@MainActor
struct CarStoreTests {
    @Test func `several changes at once each show, and stay when the car confirms them`() async throws {
        let service = StubHouseService(.confirms)
        try await withStore(service) { store in
            let car = try self.car(in: store)
            store.set(.climate(true), on: car)
            store.set(.trunk(isOpen: true), on: car)
            store.set(.limit(0.9), on: car)
            try await eventually {
                let car = try self.car(in: store)
                return car.isClimateOn == true && car.openParts == [.trunk] && car.limit == 0.9
                    && !Car.Control.allCases.contains { store.isPending($0, on: car) }
            }
            // One look at the car is enough for all three.
            try await eventually { await service.commands.last == .readCar(through: "car.lock") }
            #expect(await service.commands.count == 4)
        }
    }

    @Test func `a car that never answers stays locked, and the app says so`() async throws {
        try await withStore(StubHouseService(.ignores)) { store in
            store.set(.locked(false), on: try car(in: store))
            try await eventually { try car(in: store).isLocked == false }
            try await eventually { store.notice == "Car didn’t respond" }
            #expect(try car(in: store).isLocked == true)
        }
    }

    @Test func `a horn that can't be reached says so`() async throws {
        try await withStore(StubHouseService(.fails)) { store in
            store.set(.honk, on: try car(in: store))
            try await eventually { store.notice == "The car couldn’t be reached" }
        }
    }

    @Test func `it can be saved with its controls, and opened without them`() throws {
        var car = try #require(House.demo.car)
        #expect(try JSONDecoder().decode(Car.self, from: JSONEncoder().encode(car)).controls == car.controls)
        car.controls = nil
        #expect(!String(decoding: try JSONEncoder().encode(car), as: UTF8.self).contains("controls"))
        #expect(car.command(for: .locked(true)) == nil)
    }

    @Test(arguments: [("MODEL S", "Model S"), ("BMW", "BMW"), ("Car", "Car")])
    func `its name doesn't shout`(name: String, title: String) {
        #expect(Car(id: "car", name: name).title == title)
    }

    private func car(in store: HouseStore) throws -> Car { try #require(store.house?.car) }

    private func withStore(_ service: StubHouseService, _ test: (HouseStore) async throws -> Void) async throws {
        let store = HouseStore(service: service, responseTimeout: .milliseconds(50))
        let following = Task { await store.run() }
        defer { following.cancel() }
        try await eventually { store.status == .live }
        try await test(store)
    }
}
