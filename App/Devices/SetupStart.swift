/// What a setup begins with.
enum SetupStart: Equatable, Hashable, Sendable {
    /// Goes on with one that Home Assistant began itself, for something it found or that has to be signed in to again.
    case waiting(Setup.ID)
    case add(kind: String)
    /// Adds something that is already there once more, which gives it the new address.
    case addAgain(kind: String)
    /// Changes something that is already there. `entry` is its Home Assistant config entry.
    case change(entry: String, kind: String)

    /// Whether nobody but this app would miss the setup. Home Assistant wouldn't find a device again soon.
    var isOurs: Bool { if case .waiting = self { false } else { true } }
}
