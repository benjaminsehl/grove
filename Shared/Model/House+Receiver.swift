/// The theatre's receiver as a room for music. It can't join the speakers' groups, so it plays next to them.
extension House {
    /// The receiver, when it answers.
    var reachableReceiver: MediaPlayer? {
        theatre.map(\.receiver).flatMap { $0.state == .unreachable ? nil : $0 }
    }

    /// The receiver, when a favorite plays there too.
    func receiver(for favorite: Favorite) -> MediaPlayer? {
        reachableReceiver.flatMap { favorite.volumes[$0.id] == nil ? nil : $0 }
    }

    /// What the Media page opens on, unless something was chosen: a film or game that is on, or else the music that plays.
    /// What is paused only comes on show when nothing plays.
    func player(onShow id: MediaPlayer.ID?) -> MediaPlayer? {
        if let chosen = pictures.first(where: { $0.id == id }) { return chosen }
        if id == nil, let picture = pictures.first, picture.state == .playing || picture.kind == .console || !isMusicPlaying { return picture }
        return music(onShow: id)
    }

    private var isMusicPlaying: Bool { mainLeader?.state == .playing || reachableReceiver?.state == .playing }

    /// The receiver when it was chosen or is the only one playing, or else a group.
    private func music(onShow id: MediaPlayer.ID?) -> MediaPlayer? {
        guard let receiver = reachableReceiver, receiver.hasMusic else { return leader(withMember: id) }
        if id == receiver.id { return receiver }
        return id == nil && receiver.state == .playing && mainLeader?.state != .playing ? receiver : leader(withMember: id)
    }

    /// Everything to switch between besides the one on show: what plays, and always a way back to the speakers.
    func choices(besides shown: MediaPlayer) -> [MediaPlayer] {
        pictures + music(besides: shown)
    }

    private func music(besides shown: MediaPlayer) -> [MediaPlayer] {
        let groups = leaders.filter { $0.state == .playing || $0.id == shown.id }
        guard let receiver = reachableReceiver, receiver.hasMusic else {
            return groups.isEmpty && shown.hasPicture ? [mainLeader].compactMap { $0 }.filter(\.hasSong) : groups
        }
        let ways = groups.isEmpty ? [mainLeader].compactMap { $0 } : groups
        return ways + [receiver]
    }
}

extension MediaPlayer {
    /// Whether a receiver has music of its own on. With a film or a game it is only on, and never playing or paused.
    var hasMusic: Bool { kind == .receiver && title != nil && (state == .playing || state == .paused) }

    /// Whether there is a song to show.
    var hasSong: Bool { title != nil || state == .playing }

    /// How loud a room starts when nothing better is known. A receiver counts from much softer than a speaker does.
    var startingVolume: Double { volume ?? (kind == .receiver ? 0.35 : 0.2) }
}
