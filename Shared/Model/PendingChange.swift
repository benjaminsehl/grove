import Foundation

/// What a device was last asked to do, until the house confirms it.
struct PendingChange {
    let change: UUID
    let target: DeviceState
    /// Whether somebody else says so when it fails.
    var isQuiet = false
}
