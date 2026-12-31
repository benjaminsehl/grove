import Foundation

/// One entry of `history/history_during_period`, which uses one-letter keys like `EntityUpdate`.
struct PastState: Decodable, Sendable {
    let state: String
    let attributes: [String: JSONValue]?
    let updated: Double

    enum CodingKeys: String, CodingKey {
        case state = "s"
        case attributes = "a"
        case updated = "lu"
    }

    /// Unreachable heaters have no temperature, which leaves a gap.
    var temperature: TemperatureReading {
        TemperatureReading(
            time: time, degrees: attributes?["current_temperature"]?.number,
            isHeating: attributes?["hvac_action"]?.string == Climate.Activity.heating.rawValue
        )
    }

    /// What it was like outside, when this is the weather's state.
    var outside: OutsideHours.Hour? {
        attributes?["temperature"]?.number.map { degrees in
            OutsideHours.Hour(time: time, degrees: degrees, clouds: (attributes?["cloud_coverage"]?.number ?? 60) / 100)
        }
    }

    /// What came down then, when this is the weather's state.
    var spell: SnowCover.Spell? {
        attributes?["temperature"]?.number.map { degrees in
            SnowCover.Spell(start: time, falling: Outdoors.Falling(homeAssistantCondition: state), degrees: degrees)
        }
    }

    private var time: Date { Date(timeIntervalSince1970: updated) }
}
