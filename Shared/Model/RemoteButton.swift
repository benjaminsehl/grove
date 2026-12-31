/// A button on the remote of an Apple TV, an Xbox or a TV.
enum RemoteButton: Codable, CaseIterable, Sendable {
    case up, down, left, right, select, back, home, skipBack, skipForward
}
