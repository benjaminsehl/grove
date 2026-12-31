enum LightState: Codable, Equatable, Sendable {
    case off
    /// Brightness runs from 0 to 1. It is nil when the light can't dim, or hasn't said yet.
    case on(brightness: Double?)
    case unreachable

    var isOn: Bool {
        if case .on = self { true } else { false }
    }

    var brightness: Double? {
        if case .on(let brightness) = self { brightness } else { nil }
    }

    /// Whether a light reporting this state has done what `target` asked for.
    func satisfies(_ target: LightState) -> Bool {
        guard case .on(let wanted?) = target else { return isOn == target.isOn && self != .unreachable }
        guard let brightness else { return false }
        return abs(brightness - wanted) < 0.02
    }
}
