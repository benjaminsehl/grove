import Foundation

/// The song or film on show on the Lock Screen, in Control Center and in the Dynamic Island, with all it takes to
/// control it without the app.
struct PlayingCard: Codable, Equatable, Sendable {
    /// There is one card for the whole house, whatever plays.
    var id = "house"
    var player: MediaPlayer
    /// Where it plays.
    let place: String
    /// How loud everything is that makes its sound. The first one stands for the rest.
    var levels: [Level]

    struct Level: Codable, Equatable, Sendable {
        let id: MediaPlayer.ID
        var volume: Double
    }

    /// Nil when nothing plays that can be paused again. A game or a TV doesn't say.
    init?(_ house: House) {
        guard let player = house.player(onShow: nil), player.state == .playing || player.state == .paused else { return nil }
        guard player.kind == .streamer || player.title != nil && !player.hasPicture else { return nil }
        self.player = player
        place = house.groupName(of: player)
        let speakers = player.hasPicture ? [house.sound(of: player)].compactMap { $0 } : house.group(of: player)
        let ordered = speakers.filter { $0.id == player.id } + speakers.filter { $0.id != player.id }
        levels = ordered.filter { $0.state != .unreachable }.compactMap { speaker in
            speaker.volume.map { Level(id: speaker.id, volume: $0) }
        }
    }

    var isFilm: Bool { player.hasPicture }
    var volume: Double? { levels.first?.volume }

    /// Makes everything louder or softer by as much as the first, so that a group stays in balance.
    mutating func setVolume(to volume: Double) {
        guard let old = self.volume else { return }
        for index in levels.indices { levels[index].volume = min(max(levels[index].volume + volume - old, 0), 1) }
    }

    /// Shows what a command should lead to, before the house says so.
    mutating func expect(_ command: HouseCommand) {
        let now = Date.now
        switch command {
        case .setMedia(player.id, let change):
            // The time stands still while it is paused, and goes on from there.
            player.progress = player.progress.map { moved($0, to: $0.elapsed(at: now, isPlaying: player.state == .playing), at: now) }
            player = player.applying(change)
        case .seek(player.id, let second):
            player.progress = player.progress.map { moved($0, to: second, at: now) }
        default: break
        }
    }

    private func moved(_ progress: SongProgress, to second: Double, at date: Date) -> SongProgress {
        SongProgress(duration: progress.duration, position: second, reported: date)
    }
}
