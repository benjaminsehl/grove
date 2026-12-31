import Foundation

/// A washer, dryer or dishwasher. The app only shows what it is doing.
struct Appliance: Identifiable, Codable, Equatable, Sendable {
    enum Kind: Codable, Sendable {
        case washer, dryer, dishwasher
    }

    enum State: Codable, Equatable, Sendable {
        case off, ready, scheduled, paused, finished, needsAttention
        /// At work, in the appliance's own word for it, such as "Rinsing".
        case busy(String)
        /// It answers, but hasn't said what it is doing.
        case unknown
        case unreachable
    }

    let id: String
    let kind: Kind
    var state = State.unknown
    /// When it will be done, or was. Not every appliance says.
    var finish: Date?
}
