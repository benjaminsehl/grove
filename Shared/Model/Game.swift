import Foundation

/// A game that is installed on the console.
struct Game: Identifiable, Codable, Equatable, Sendable {
    /// What the console's store calls it.
    let id: String
    let name: String
    var cover: URL?
}
