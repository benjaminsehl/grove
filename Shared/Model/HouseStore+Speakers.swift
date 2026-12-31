extension HouseStore {
    /// Adds a speaker to a group, or takes it out. Returns a speaker that is still in the group, because the
    /// group gets a new leader when the old one leaves. The last speaker stays.
    func toggle(_ speaker: MediaPlayer, inGroupOf leader: MediaPlayer) -> MediaPlayer.ID {
        guard speaker.leader == leader.id else {
            set(.leader(leader.id), on: speaker)
            return leader.id
        }
        guard let other = house?.group(of: leader).first(where: { $0.id != speaker.id }) else { return leader.id }
        set(.leader(speaker.id), on: speaker)
        return other.id
    }

    /// Makes a whole group louder or softer. Each speaker moves by as much as the leader does, so they stay in balance.
    func setVolume(ofGroup leader: MediaPlayer, to volume: Double) {
        guard let old = leader.volume else { return }
        for speaker in house?.group(of: leader) ?? [] where speaker.state != .unreachable {
            guard let own = speaker.volume else { continue }
            set(.volume(min(max(own + volume - old, 0), 1)), on: speaker)
        }
    }

    /// Adds every other speaker that answers to a group.
    func playEverywhere(from leader: MediaPlayer) {
        for speaker in house?.reachableSpeakers ?? [] where speaker.leader != leader.id {
            set(.leader(leader.id), on: speaker)
        }
    }
}
