extension Climate {
    /// "Theatre Baseboard" is just "Theatre", because the screen already says which are baseboards.
    init(_ entity: Registry.Entity, named name: String, state: EntityState?) {
        let kinds: [String: Kind] = ["floor": .floor, "baseboard": .baseboard, "thermostat": .thermostat, "fan": .fan]
        let words = name.split(separator: " ")
        let kind = words.last.flatMap { kinds[$0.lowercased()] }
        let limits = (state?.attributes["min_temp"]?.number, state?.attributes["max_temp"]?.number)
        let canCool = state?.attributes["hvac_modes"]?.strings?.contains("cool") ?? false
        self.init(
            id: entity.entity_id,
            name: kind == nil || words.count == 1 ? name : words.dropLast().joined(separator: " "),
            kind: kind ?? (canCool ? .thermostat : .baseboard)
        )
        if case (let low?, let high?) = limits, low < high { range = low...high }
        if let step = state?.attributes["target_temp_step"]?.number, step > 0 { self.step = step }
    }

    /// What it measures and does now. Its schedule is a separate entity, so that stays as it was.
    func reading(_ entity: EntityState) -> Climate {
        var climate = self
        climate.current = entity.attributes["current_temperature"]?.number
        climate.activity = entity.attributes["hvac_action"]?.string.flatMap(Activity.init)
        climate.setting = ClimateSetting(entity)
        climate.reported = entity.lastUpdated
        return climate
    }
}
