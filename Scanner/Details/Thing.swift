import Foundation

/// Something in a room to photograph and describe.
nonisolated struct Thing: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    let kind: ThingKind
    /// Where its photos go. It stays the same when the thing is renamed.
    let folder: String
    /// What the 3D scenes most need to know about it.
    var tip: String?
    /// The shots its room's list asks for, instead of the usual ones for its kind.
    var shots: [Shot]?
    var note = ""
    /// A product page, or who made it.
    var product = ""
    var width: Length?
    var depth: Length?
    var height: Length?
    var photos: [DetailPhoto] = []
    /// Shots the person said they can't take or don't need.
    var skipped: Set<String> = []
    /// Photos taken while walking around it, which show every side.
    var walkAroundPhotos = 0

    /// The shots it needs, without the skipped ones.
    var wanted: [Shot] {
        (shots ?? kind.shots).filter { !skipped.contains($0.name) }
    }

    var missing: [Shot] {
        let taken = Set(photos.map(\.shot))
        return wanted.filter { !taken.contains($0.name) && !(walkAroundPhotos > 0 && Self.sides.contains($0.name)) }
    }

    /// Whether the person hasn't added anything to it yet.
    var isUntouched: Bool { photos.isEmpty && skipped.isEmpty && walkAroundPhotos == 0 && note.isEmpty && product.isEmpty && [width, depth, height].allSatisfy { $0 == nil } }

    private static let sides: Set = ["Front", "Back", "Left side", "Right side", "Whole thing", "Whole lamp, off",
        "Whole view", "Second view", "From the front", "From one side", "Straight on"]
}
