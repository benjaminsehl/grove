/// The house's own way to start a film in the theatre: the projector, the receiver, the Apple TV and the lights.
struct MovieScript: Codable, Equatable, Sendable {
    let id: String
    /// It runs until there is a picture.
    var isRunning = false
}
