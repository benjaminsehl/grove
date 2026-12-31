extension Outdoors {
    /// Reads the state of a weather entity, such as "partlycloudy".
    init(_ entity: EntityState) {
        let falling = Falling(homeAssistantCondition: entity.state)
        self.init(
            degrees: entity.attributes["temperature"]?.number,
            clouds: Self.clouds(in: entity.state, covering: entity.attributes["cloud_coverage"]?.number),
            falling: falling, isFoggy: entity.state == "fog"
        )
    }

    /// - Parameter share: how much of the sky is covered, in percent, for services that say so.
    private static func clouds(in condition: String, covering share: Double?) -> Double? {
        switch condition {
        case "clear-night", "sunny": 0
        case "partlycloudy", "windy", "windy-variant": share.map { min(max($0 / 100, 0.15), 0.85) } ?? 0.4
        case "cloudy", "fog", "hail", "lightning", "lightning-rainy", "pouring", "rainy", "snowy", "snowy-rainy": 1
        default: share.map { $0 / 100 }
        }
    }
}

extension Outdoors.Falling {
    init?(homeAssistantCondition condition: String) {
        switch condition {
        case "snowy", "snowy-rainy": self = .snow
        case "rainy", "hail": self = .rain
        case "pouring", "lightning-rainy": self = .heavyRain
        default: return nil
        }
    }
}
