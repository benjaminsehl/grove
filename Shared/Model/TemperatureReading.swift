import Foundation

/// A temperature that was measured, which held until the next one.
struct TemperatureReading: Equatable, Sendable {
    let time: Date
    /// Nil when the device couldn't be reached.
    let degrees: Double?
    var isHeating = false
}
