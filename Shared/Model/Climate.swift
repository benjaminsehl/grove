import Foundation

/// Something that heats or cools: the main thermostat, a heated floor, a baseboard or a fan that also heats.
struct Climate: Identifiable, Codable, Equatable, Sendable {
    enum Kind: Codable, Sendable {
        case thermostat, floor, baseboard, fan
    }

    enum Activity: String, Codable, Sendable {
        case heating, cooling
    }

    let id: String
    let name: String
    let kind: Kind
    /// The coldest and warmest it can be asked for.
    var range: ClosedRange<Double> = 5...30
    /// The smallest change it accepts.
    var step = 0.5
    /// The temperature it measures now.
    var current: Double?
    /// What it is doing now, or nil when it is resting.
    var activity: Activity?
    /// Nil when it can't be reached.
    var setting: ClimateSetting?
    /// Nil when nothing in Home Assistant changes it by itself.
    var schedule: HeatingSchedule?
    var room: Room.ID?
    /// When it last reported anything new.
    var reported: Date?

    /// A working heater rarely goes this long without its temperature moving a little.
    private static let patience: TimeInterval = 3 * 3600

    /// Whether what it reports is too old to pass for how it is now.
    func isStale(at now: Date) -> Bool {
        setting != nil && reported.map { now.timeIntervalSince($0) > Self.patience } ?? false
    }

    /// Baseboards stay on, so they only get a switch to come back from off.
    var canSwitch: Bool { setting.map { kind != .baseboard || $0.mode == .off } ?? false }

    /// A copy with the changes that are meant for it or its schedule.
    func setting(_ states: [String: DeviceState]) -> Climate {
        var climate = self
        if case .climate(let change) = states[id] {
            climate.setting = setting?.changed(to: change) ?? change
        }
        if let id = schedule?.id, case .schedule(let isRunning) = states[id] {
            climate.schedule?.isRunning = isRunning
        }
        return climate
    }
}
