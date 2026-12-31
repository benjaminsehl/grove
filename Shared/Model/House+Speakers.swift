import Foundation

/// Speakers play in groups, and one of each group leads.
extension House {
    var speakers: [MediaPlayer] { players.filter { $0.kind == .speaker } }

    var reachableSpeakers: [MediaPlayer] { speakers.filter { $0.state != .unreachable } }

    var leaders: [MediaPlayer] { reachableSpeakers.filter { $0.leader == $0.id } }

    /// The group to show first: one that is playing, or else one with something to play.
    var mainLeader: MediaPlayer? {
        leaders.first { $0.state == .playing } ?? leaders.first { $0.title != nil } ?? leaders.first
    }

    func group(of leader: MediaPlayer) -> [MediaPlayer] {
        leader.kind != .speaker ? [leader] : speakers.filter { $0.leader == leader.id }
    }

    /// How loud each speaker of a group is.
    func volumes(inGroupOf leader: MediaPlayer) -> [MediaPlayer.ID: Double] {
        let levels = group(of: leader).filter { $0.state != .unreachable }.map { ($0.id, $0.volume ?? 0.2) }
        return Dictionary(uniqueKeysWithValues: levels)
    }

    /// The leader of the group a speaker is in, or else of the main group.
    func leader(withMember id: MediaPlayer.ID?) -> MediaPlayer? {
        let leader = speakers.first { $0.id == id }?.leader
        return leaders.first { $0.id == leader } ?? mainLeader
    }

    /// Where a group plays, short enough for one line.
    func groupName(of leader: MediaPlayer) -> String {
        if leader.hasPicture { return leader.room.flatMap(room)?.name ?? leader.name }
        let names = group(of: leader).map(\.name)
        if names.count <= 2 { return names.formatted(.list(type: .and)) }
        return names.count == reachableSpeakers.count ? "Everywhere" : "\(names.count) speakers"
    }
}
