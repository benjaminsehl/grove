/// What a heater or thermostat has been asked to do.
struct ClimateSetting: Codable, Equatable, Sendable {
    enum Mode: String, Codable, CaseIterable, Sendable {
        case auto, heat, cool, off
    }

    /// In auto, the two temperatures have to stay at least this far apart.
    static let smallestGap = 2.0

    var mode: Mode
    /// Heat when it gets colder than this.
    var warmTo: Double?
    /// Cool when it gets hotter than this.
    var coolTo: Double?

    /// This setting after a change. Temperatures the change leaves out stay as they are.
    func changed(to change: ClimateSetting) -> ClimateSetting {
        ClimateSetting(mode: change.mode, warmTo: change.warmTo ?? warmTo, coolTo: change.coolTo ?? coolTo)
    }

    /// Whether a device reporting this setting has done what `target` asked for. Only the temperatures the
    /// target's mode uses count, and devices may round them.
    func satisfies(_ target: ClimateSetting) -> Bool {
        func agree(_ own: Double?, _ wanted: Double?) -> Bool {
            guard let wanted else { return true }
            return own.map { abs($0 - wanted) < 0.3 } ?? false
        }
        guard mode == target.mode else { return false }
        return switch mode {
        case .auto: agree(warmTo, target.warmTo) && agree(coolTo, target.coolTo)
        case .heat: agree(warmTo, target.warmTo)
        case .cool: agree(coolTo, target.coolTo)
        case .off: true
        }
    }
}
