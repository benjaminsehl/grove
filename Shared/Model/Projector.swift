/// The theatre's projector.
struct Projector: Codable, Identifiable, Equatable, Sendable {
    enum State: Codable, Sendable {
        case off, on, unreachable
    }

    /// A lamp takes up to half a minute to warm up or cool down, and shouldn't be switched back meanwhile.
    enum Change: Codable, Sendable {
        case warming, cooling
    }

    let id: String
    var state = State.unreachable
    var change: Change?
}
