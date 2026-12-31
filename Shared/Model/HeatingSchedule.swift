import Foundation

/// The part of Home Assistant that changes a heater's temperature through the day. It can be paused.
struct HeatingSchedule: Codable, Equatable, Sendable {
    let id: String
    var isRunning: Bool
    /// Nil when it wasn't made by this app, or this sign-in isn't allowed to read it.
    var plan: HeatingPlan?
    /// When it started asking the heater for a temperature, while it is still at it. That normally takes seconds.
    var askingSince: Date?
}
