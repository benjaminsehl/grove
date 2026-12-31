/// Home Assistant calls auto "heat_cool", and gives it two temperatures where the other modes have one.
extension ClimateSetting.Mode {
    init?(homeAssistantName: String) {
        self.init(rawValue: homeAssistantName == "heat_cool" ? "auto" : homeAssistantName)
    }

    var homeAssistantName: String { self == .auto ? "heat_cool" : rawValue }
}

extension ClimateSetting {
    init?(_ entity: EntityState) {
        guard let mode = Mode(homeAssistantName: entity.state) else { return nil }
        let single = entity.attributes["temperature"]?.number
        self.init(
            mode: mode,
            warmTo: entity.attributes["target_temp_low"]?.number ?? (mode == .cool ? nil : single),
            coolTo: entity.attributes["target_temp_high"]?.number ?? (mode == .cool ? single : nil)
        )
    }

    var homeAssistantTemperatures: [String: JSONValue] {
        let values = switch mode {
        case .auto: ["target_temp_low": warmTo, "target_temp_high": coolTo]
        case .cool: ["temperature": coolTo]
        case .heat, .off: ["temperature": warmTo]
        }
        return values.compactMapValues { $0.map(JSONValue.number) }
    }
}
