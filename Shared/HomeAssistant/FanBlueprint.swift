/// One fan, with the other entries Home Assistant has for the same device: its heater and its sensors.
struct FanBlueprint: Sendable {
    /// What is known before the first state arrives.
    let fan: Fan
    private let dustSensor: String?
    private let filterSensor: String?

    init(
        _ entity: Registry.Entity, named name: (Registry.Entity) -> String, in registry: Registry,
        states: [String: EntityState]
    ) {
        let siblings = registry.entities.filter {
            $0.device_id != nil && $0.device_id == entity.device_id && $0.hidden_by == nil && states[$0.entity_id] != nil
        }
        func sensor(_ ending: String) -> String? {
            siblings.first { $0.domain == "sensor" && $0.entity_id.hasSuffix(ending) }?.entity_id
        }
        fan = Fan(
            id: entity.entity_id,
            // A purifier's name already says what it is.
            name: name(entity).replacing("Purifier Fan", with: "Purifier"),
            heater: siblings.filter { $0.domain == "climate" }
                .map { Climate($0, named: name($0), state: states[$0.entity_id]) }
                .first { $0.kind == .fan }
        )
        dustSensor = sensor("_pm_2_5")
        filterSensor = sensor("_filter_life")
    }

    var entityIDs: [String] {
        [fan.id, fan.heater?.id, dustSensor, filterSensor].compactMap(\.self)
    }

    func fan(named name: String, from states: [String: EntityState]) -> Fan {
        var fan = Fan(id: fan.id, name: name, heater: fan.heater)
        guard let entity = states[fan.id], entity.isReachable else { return fan }
        func percent(_ key: String) -> Double? { entity.attributes[key]?.number.map { $0 / 100 } }
        func reading(_ sensor: String?) -> Double? { sensor.flatMap { states[$0] }.flatMap { Double($0.state) } }

        fan.state = entity.state == "on" ? .on : .off
        fan.speed = fan.isOn ? percent("percentage") : nil
        fan.speedStep = entity.canSetFanSpeed ? percent("percentage_step").flatMap { $0 > 0 ? $0 : nil } ?? 0.01 : nil
        fan.presets = entity.attributes["preset_modes"]?.strings ?? []
        fan.preset = entity.attributes["preset_mode"]?.string
        fan.heater = fan.heater.map { heater in states[heater.id].map(heater.reading) ?? heater }
        fan.dust = reading(dustSensor)
        fan.filterLeft = reading(filterSensor).map { $0 / 100 }
        return fan
    }
}

private extension EntityState {
    /// Bit 1 of a fan's features. An on and off fan still reports a step, of 100%.
    var canSetFanSpeed: Bool { Int(attributes["supported_features"]?.number ?? 0) & 1 != 0 }
}
