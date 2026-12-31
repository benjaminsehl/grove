import Foundation

/// One tape measurement of a room, such as the ceiling height.
nonisolated struct Measurement: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var length: Length?
}
