import Foundation

extension Room {
    /// What its lights are doing, together.
    var status: String {
        if lights.isEmpty { return "No lights" }
        guard !reachableLights.isEmpty else { return "Offline" }
        guard isLit else { return "Off" }
        return dimmers.isEmpty ? "On" : brightness.formatted(.percent.precision(.fractionLength(0)))
    }
}
