import Foundation

/// A playlist, album or song on Spotify that the speakers can play.
struct Music: Identifiable, Codable, Hashable, Sendable {
    /// Spotify's own name for it, such as `spotify:playlist:abc`.
    let uri: String
    let title: String
    /// Who made it, or how many songs it has.
    var detail: String?
    var artwork: URL?

    var id: String { uri }
}
