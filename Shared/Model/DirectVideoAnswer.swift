/// What the house answers when a device asks for a camera's video straight from it, over WebRTC.
enum DirectVideoAnswer: Equatable, Sendable {
    /// The video it will send, as a WebRTC session description.
    case description(String)
    /// An address to try, as a WebRTC candidate.
    case route(String)
}
