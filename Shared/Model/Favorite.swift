import Foundation

/// Music with the rooms it plays in and how loud, started with one tap.
struct Favorite: Identifiable, Codable, Equatable, Sendable {
    var id = UUID()
    var name: String
    var music: Music
    /// The speakers that play it, and maybe the theatre's receiver, each with a volume from 0 to 1.
    var volumes: [MediaPlayer.ID: Double]
    var isShuffled = true
}

extension House {
    /// The speakers a favorite plays on that answer.
    func speakers(for favorite: Favorite) -> [MediaPlayer] {
        reachableSpeakers.filter { favorite.volumes[$0.id] != nil }
    }

    /// Sets each volume while the old music still plays, so nothing starts loud. Then brings the favorite's rooms
    /// together and plays. Empty when none of them answer.
    ///
    /// Rooms that aren't in the favorite keep their music. When the speaker that leads a group leaves it, Sonos hands
    /// the music to one that stays, so it is the favorite's rooms that leave. Leaders go last, or the music could be
    /// handed to a room that is about to leave too.
    func commands(toPlay favorite: Favorite) -> [HouseCommand] {
        let rooms = speakers(for: favorite)
        let volumes = rooms.compactMap { room in
            favorite.volumes[room.id].map { HouseCommand.setMedia(room.id, .volume($0)) }
        }
        let shared = Set(reachableSpeakers.filter { !rooms.contains($0) }.compactMap(\.leader))
        let leaving = rooms.filter { room in room.leader.map(shared.contains) ?? false }
        let leavingInOrder = leaving.filter { $0.leader != $0.id } + leaving.filter { $0.leader == $0.id }
        guard let lead = rooms.first(where: { $0.leader == $0.id && !leaving.contains($0) }) ?? rooms.first else { return [] }
        let joining = rooms.filter { $0.id != lead.id && ($0.leader != lead.id || leaving.contains($0)) }
        return volumes
            + leavingInOrder.map { .setMedia($0.id, .leader($0.id)) }
            + joining.map { .setMedia($0.id, .leader(lead.id)) }
            + [.play(favorite.music, on: lead.id)]
            // Sonos starts at the first song whatever the order, so shuffled music skips it.
            + [.shuffle(lead.id, favorite.isShuffled)] + (favorite.isShuffled ? [.next(lead.id)] : [])
    }

    /// The group playing a favorite in its own rooms, if there is one.
    func leader(playing favorite: Favorite) -> MediaPlayer? {
        let rooms = Set(speakers(for: favorite).map(\.id))
        return leaders.first {
            $0.state == .playing && $0.playlist == favorite.music.title && Set(group(of: $0).map(\.id)) == rooms
        }
    }

    /// The rooms of a favorite, short enough to go under its cover.
    func roomNames(of favorite: Favorite) -> String {
        let names = (speakers + [theatre?.receiver].compactMap { $0 }).filter { favorite.volumes[$0.id] != nil }.map(\.name)
        guard let first = names.first else { return "" }
        return names.count == 1 ? first : "\(first) +\(names.count - 1)"
    }
}
