import Foundation

/// A photo of one thing.
nonisolated struct DetailPhoto: Codable, Equatable, Identifiable, Sendable {
    enum Source: String, Codable, Sendable { case camera, library }

    /// Inside the room's details folder, such as `persian-rug/edge-1.jpg`.
    let file: String
    /// The name of the shot it answers.
    let shot: String
    /// Pixels, the way up it's seen.
    let width: Int
    let height: Int
    let source: Source
    var addedAt = Date.now

    var id: String { file }
}
