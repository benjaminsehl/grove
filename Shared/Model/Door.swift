import Foundation

/// A door with a smart lock.
struct Door: Codable, Identifiable, Equatable, Sendable {
    enum State: Codable, Sendable {
        case locked, unlocked, jammed, unreachable
    }

    let id: String
    let name: String
    var state: State
    /// When it got into this state. Missing while it is moving or offline.
    var since: Date?
}
