import Foundation

/// What Home Assistant says about one entity right now.
struct EntityState: Equatable, Sendable {
    var state: String
    var attributes: [String: JSONValue]
    /// When `state` last changed. A new attribute doesn't count.
    var lastChanged: Date?
    /// When it last reported anything new.
    var lastUpdated: Date?

    var isReachable: Bool { state != "unavailable" && state != "unknown" }
    var friendlyName: String? { attributes["friendly_name"]?.string }
    var isHueRoom: Bool { attributes["is_hue_group"]?.bool == true }
    /// The entities a light group stands for.
    var members: [String] { attributes["entity_id"]?.strings ?? [] }

    /// When an automation that is still busy started.
    var runningSince: Date? {
        guard let runs = attributes["current"]?.number, runs > 0 else { return nil }
        return attributes["last_triggered"]?.string.flatMap(Date.init(homeAssistantText:))
    }

    var isDimmable: Bool {
        (attributes["supported_color_modes"]?.strings ?? []).contains { $0 != "onoff" }
    }

    var lightState: LightState {
        guard isReachable else { return .unreachable }
        guard state == "on" else { return .off }
        return .on(brightness: isDimmable ? attributes["brightness"]?.number.map { $0 / 255 } : nil)
    }
}
