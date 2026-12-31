/// What is worth walking over for.
extension Door {
    var needsYou: Bool { state != .locked }
}

extension Appliance {
    var needsYou: Bool { state == .finished || state == .needsAttention }

    /// Whether there is nothing to tell about it.
    var isIdle: Bool {
        switch state {
        case .off, .ready, .unknown, .unreachable: true
        case .scheduled, .paused, .finished, .needsAttention, .busy: false
        }
    }
}
