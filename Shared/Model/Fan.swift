/// A fan or an air purifier.
struct Fan: Identifiable, Codable, Equatable, Sendable {
    enum State: Codable, Sendable {
        case off, on, unreachable
    }

    let id: String
    let name: String
    var state = State.unreachable
    /// From 0 to 1. Nil when it is off, chooses its own speed or has only one.
    var speed: Double?
    /// The smallest change in speed it accepts. Nil when it only turns on and off.
    var speedStep: Double?
    /// Ways it can run by itself, such as "auto" and "night".
    var presets: [String] = []
    var preset: String?
    /// The heating side of a fan that also heats.
    var heater: Climate?
    /// Fine dust (PM2.5) in micrograms per cubic metre, when it measures it.
    var dust: Double?
    /// How much of its filter is left, from 0 to 1.
    var filterLeft: Double?

    var isOn: Bool { state == .on }
    /// Whether there is more to it than on and off.
    var hasSettings: Bool { speedStep != nil || !presets.isEmpty || heater != nil }

    /// The closest speed the fan has, short of off.
    func nearestSpeed(to speed: Double) -> Double {
        guard let speedStep else { return speed }
        return min(1, max(1, (speed / speedStep).rounded()) * speedStep)
    }

    func applying(_ change: FanChange) -> Fan {
        var fan = self
        switch change {
        case .power(let isOn):
            fan.state = isOn ? .on : .off
        case .speed(let speed):
            fan.state = .on
            fan.speed = speed
            fan.preset = nil
        case .preset(let preset):
            fan.state = .on
            fan.speed = nil
            fan.preset = preset
        }
        return fan
    }

    func satisfies(_ change: FanChange) -> Bool {
        switch change {
        case .power(let isOn): self.isOn == isOn && state != .unreachable
        case .speed(let wanted): isOn && speed.map { abs($0 - wanted) < 0.02 } ?? false
        case .preset(let wanted): isOn && preset == wanted
        }
    }
}
