import Foundation

/// Something a room is known to have.
nonisolated struct WantedThing: Codable, Equatable, Sendable {
    let name: String
    let kind: ThingKind
    var tip: String?
    /// The photos to ask for, instead of the usual ones for its kind.
    var shots: [Shot]?
}
