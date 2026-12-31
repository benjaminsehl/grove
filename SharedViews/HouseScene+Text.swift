import Foundation

extension HouseScene {
    /// Or that it is still starting. Nothing for a scene that never ran.
    func lastRunText(at now: Date) -> String? {
        if isRunning == true { return "Starting…" }
        return lastRun.map { "Set \($0.moment(at: now))" }
    }
}
