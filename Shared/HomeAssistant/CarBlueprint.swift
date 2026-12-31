import Foundation

/// The car, and the entities that say how it is and change it.
///
/// The Tesla integration also lists locks, a heater, a speaker and a sensor for someone in the seat. None of those
/// belong to the house: a car's lock isn't a door, and someone in the car isn't someone at home.
///
/// It also has buttons to start the car without a key and to open the garage. Those are left out on purpose.
struct CarBlueprint: Sendable {
    private static let platform = "tesla_fleet"
    /// The windows, trunk and frunk are covers. The doors are only sensors.
    private static let parts: [(key: String, part: Car.Part)] = [
        ("binary_sensor.vehicle_state_df", .door), ("binary_sensor.vehicle_state_dr", .door),
        ("binary_sensor.vehicle_state_pf", .door), ("binary_sensor.vehicle_state_pr", .door),
        ("cover.windows", .window), ("cover.vehicle_state_rt", .trunk), ("cover.vehicle_state_ft", .frunk),
    ]
    private static let facts = [
        "sensor.charge_state_battery_level", "sensor.charge_state_battery_range", "sensor.charge_state_charging_state",
        "sensor.charge_state_minutes_to_full_charge", "sensor.climate_state_inside_temp", "lock.vehicle_state_locked",
        "binary_sensor.state", "binary_sensor.vehicle_state_is_user_present", "device_tracker.location",
    ]

    private static let controls: [Car.Control: String] = [
        .lock: "lock.vehicle_state_locked", .climate: "climate.driver_temp", .temperature: "climate.driver_temp",
        .defrost: "switch.climate_state_defrost_mode", .charging: "switch.charge_state_charging_state",
        .limit: "number.charge_state_charge_limit_soc", .trunk: "cover.vehicle_state_rt", .frunk: "cover.vehicle_state_ft",
        .windows: "cover.windows", .sentry: "switch.vehicle_state_sentry_mode", .lights: "button.flash_lights",
        .horn: "button.honk",
    ]

    private let id: String
    private let name: String
    /// The entity for each fact, by its kind and what the integration calls it. Unlike an entity's id, that never changes.
    private let entities: [String: String]

    var entityIDs: [String] { entities.values.sorted() }

    /// The first car in the list.
    init?(in registry: Registry) {
        func key(of entity: Registry.Entity) -> String { "\(entity.domain).\(entity.translation_key ?? "")" }
        let known = Set(Self.facts + Self.parts.map(\.key) + Self.controls.values)
        let own = registry.entities.filter { Self.owns($0) && known.contains(key(of: $0)) }
        guard let battery = own.first(where: { key(of: $0) == Self.facts[0] }), let device = battery.device_id else { return nil }
        let info = registry.devices.first { $0.id == device }
        id = device
        name = info?.name_by_user ?? info?.name ?? "Car"
        entities = Dictionary(own.filter { $0.device_id == device }.map { (key(of: $0), $0.entity_id) }) { first, _ in first }
    }

    static func owns(_ entity: Registry.Entity) -> Bool { entity.platform == platform }

    func car(from states: [String: EntityState]) -> Car {
        func entity(_ key: String) -> EntityState? {
            entities[key].flatMap { states[$0] }.flatMap { $0.isReachable ? $0 : nil }
        }
        func number(_ key: String) -> Double? { entity(key).flatMap { Double($0.state) } }
        func isOn(_ control: Car.Control) -> Bool? { Self.controls[control].flatMap(entity).map { $0.state != "off" } }

        let status = entity("binary_sensor.state")
        // After a restart with the car asleep, Home Assistant knows nothing about it, yet shows its trunk and frunk as open.
        // The doors come in the same reading, stay unknown until then, and no command changes them.
        let doors = Self.parts.filter { $0.part == .door }.compactMap { entities[$0.key] }.compactMap { states[$0] }
        let isRead = doors.isEmpty || doors.contains(where: \.isReachable)
        let openParts = Set(Self.parts.filter { isRead && ["on", "open"].contains(entity($0.key)?.state) }.map(\.part))
        return Car(
            id: id,
            name: name,
            battery: number("sensor.charge_state_battery_level").map { $0 / 100 },
            range: number("sensor.charge_state_battery_range"),
            charging: entity("sensor.charge_state_charging_state").flatMap {
                Car.Charging(homeAssistantName: $0.state)?.switched(on: isOn(.charging))
            },
            fullAt: entity("sensor.charge_state_minutes_to_full_charge").flatMap { Date(homeAssistantText: $0.state) },
            isLocked: entity("lock.vehicle_state_locked").map { $0.state == "locked" },
            inside: number("sensor.climate_state_inside_temp"),
            openParts: Car.Part.allCases.filter(openParts.contains),
            isHome: entity("device_tracker.location")?.state == "home",
            isInUse: entity("binary_sensor.vehicle_state_is_user_present")?.state == "on",
            asleepSince: status?.state == "off" ? status?.lastChanged : nil,
            limit: number("number.charge_state_charge_limit_soc").map { $0 / 100 },
            isClimateOn: isOn(.climate),
            target: entity("climate.driver_temp")?.attributes["temperature"]?.number,
            isDefrosting: isOn(.defrost),
            isOnGuard: isOn(.sentry),
            // One that Home Assistant has switched off has no state at all.
            controls: Self.controls.compactMapValues { entities[$0] }.filter { states[$0.value] != nil }
        )
    }
}

private extension Car.Charging {
    init?(homeAssistantName name: String) {
        switch name {
        case "disconnected": self = .unplugged
        case "starting", "charging": self = .charging
        case "stopped": self = .waiting
        case "complete": self = .full
        case "no_power": self = .noPower
        default: return nil
        }
    }

    /// After someone starts or stops it, the switch knows at once, and the sensor up to ten minutes later.
    func switched(on isOn: Bool?) -> Self {
        switch (self, isOn) {
        case (.waiting, true), (.full, true): .charging
        case (.charging, false): .waiting
        default: self
        }
    }
}
