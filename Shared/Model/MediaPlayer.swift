import Foundation

/// A speaker, TV, receiver, streaming box or games console.
struct MediaPlayer: Identifiable, Codable, Equatable, Sendable {
    enum Kind: Codable, Sendable {
        case speaker, tv, receiver, streamer, console
    }

    enum State: Codable, Sendable {
        case off, idle, paused, playing, unreachable
    }

    /// Whose remote and apps a screen has.
    enum System: Codable, Sendable {
        case appleTV, xbox, samsung, android
    }

    let id: String
    let name: String
    let kind: Kind
    /// Nil for what has no picture.
    var system: System?
    var state = State.unreachable
    /// From 0 to 1, or nil when it doesn't say.
    var volume: Double?
    /// Some TVs only go louder or softer, one step at a time.
    var canSetVolume = true
    var title: String?
    var artist: String?
    /// The playlist the song comes from.
    var playlist: String?
    /// What the player calls the song, which tells where it comes from.
    var content: String?
    /// The song's cover.
    var artwork: URL?
    /// Nil for radio and anything else without an end.
    var progress: SongProgress?
    /// The speaker whose music this one plays. A speaker on its own leads itself.
    var leader: String?
    /// The input it is on, and the ones it has.
    var source: String?
    var sources: [String] = []
    /// Some TVs can be turned off from here but not on.
    var canTurnOn = true
    /// The entry that turns it on, when its own can't.
    var starter: String?
    /// The switch that says whether a TV only shows a painting, for a TV that can.
    var artSwitch: String?
    /// The sensor that says which app is open on a TV that doesn't say so itself.
    var appSensor: String?
    /// Whether it is showing a painting now, which counts as off.
    var isShowingArt = false
    /// Whether its app sensor names one that is open. Nothing else a TV with paintings says about itself can be trusted.
    var isInApp = false
    /// The entry that takes the buttons of its remote.
    var remote: String?
    var room: Room.ID?

    var isOn: Bool { state != .off && state != .unreachable }

    func applying(_ change: MediaChange) -> MediaPlayer {
        var player = self
        switch change {
        case .playing(let isPlaying): player.state = isPlaying ? .playing : .paused
        case .power(let isOn):
            player.state = isOn ? .idle : .off
            player.isShowingArt = false
        case .volume(let volume): player.volume = volume
        case .leader(let leader): player.leader = leader
        case .source(let source): player.source = source
        }
        return player
    }

    func satisfies(_ change: MediaChange) -> Bool {
        switch change {
        case .playing(let isPlaying): (state == .playing) == isPlaying && state != .unreachable
        case .power(let isOn): self.isOn == isOn && state != .unreachable
        case .volume(let wanted): volume.map { abs($0 - wanted) < 0.02 } ?? false
        case .leader(let wanted): leader == wanted
        case .source(let wanted): source == wanted
        }
    }
}
