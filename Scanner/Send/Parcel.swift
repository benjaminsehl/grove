import Foundation

/// A zip ready to send, and the files in it with when each last changed.
nonisolated struct Parcel: Identifiable, Sendable {
    let zip: URL
    let files: [String: Date]
    var id: URL { zip }
}
