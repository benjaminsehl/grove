extension MediaPlayer {
    /// Says that it is still turning on or off until it answers.
    func status(isSwitching: Bool) -> String {
        if isSwitching { return isOn ? "Turning on…" : "Turning off…" }
        return switch state {
        case .unreachable: "Offline"
        case .off: canTurnOn ? "Off" : "Off, use its remote to turn it on"
        case .playing: title ?? "Playing"
        case .paused: title.map { "\($0), paused" } ?? "Paused"
        case .idle: kind == .streamer ? "Nothing playing" : "On"
        }
    }
}
