import Foundation

/// A saved set of changes that runs with one tap, such as Sleep.
struct HouseScene: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let name: String
    var lastRun: Date?
    /// Whether it is still going, such as until the projector has a picture. Nil for one that is done at once.
    var isRunning: Bool?
}
