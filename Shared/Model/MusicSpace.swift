import Foundation

/// A part of the house that hears the same music, and what the family likes to hear there.
struct MusicSpace: Identifiable, Codable, Equatable, Sendable {
    /// In the order a favorite looks for its space, so the whole house comes last.
    enum Kind: String, Codable, CaseIterable, Sendable {
        case mainFloor, gym, office, wholeHouse

        var name: String {
            switch self {
            case .mainFloor: "Main floor"
            case .gym: "Gym"
            case .office: "Office"
            case .wholeHouse: "Whole house"
            }
        }
    }

    let kind: Kind
    /// Words to search playlists with.
    var tastes: [String]

    var id: Kind { kind }

    init(kind: Kind, tastes: [String]) {
        self.kind = kind
        self.tastes = tastes
    }

    /// What a space starts with, until the family changes it.
    init(_ kind: Kind) {
        let tastes = switch kind {
        case .mainFloor: ["Family favorites", "Feel good", "Family dinner"]
        case .gym: ["Workout", "Running"]
        case .office: ["Focus", "Electronic", "Hip hop"]
        case .wholeHouse: ["Feel good", "House party"]
        }
        self.init(kind: kind, tastes: tastes)
    }

    /// Leaves out empty tastes and ones that are there already.
    static func tidy(_ tastes: [String]) -> [String] {
        var seen: Set<String> = []
        return tastes.map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
    }

    /// Takes the best playlist of each taste, then the second best, and so on. Each one says which taste it is for.
    static func mix(_ found: [(taste: String, playlists: [Music])], limit: Int = 15) -> [Music] {
        var seen: Set<String> = []
        let longest = found.map(\.playlists.count).max() ?? 0
        let mixed = (0..<longest).flatMap { place in
            found.compactMap { taste, playlists -> Music? in
                guard playlists.indices.contains(place), seen.insert(playlists[place].uri).inserted else { return nil }
                var music = playlists[place]
                music.detail = taste
                return music
            }
        }
        return Array(mixed.prefix(limit))
    }
}

extension House {
    /// The spaces that have a speaker.
    var musicSpaces: [MusicSpace.Kind] {
        MusicSpace.Kind.allCases.filter { !speakers(in: $0).isEmpty }
    }

    func speakers(in space: MusicSpace.Kind) -> [MediaPlayer] {
        let rooms: [Room]
        switch space {
        case .mainFloor: rooms = floors.filter { $0.name.localizedStandardContains("main") }.flatMap(\.rooms)
        case .gym, .office: rooms = self.rooms.filter { $0.name == space.name }
        case .wholeHouse: return speakers
        }
        let ids = Set(rooms.map(\.id))
        return speakers.filter { $0.room.map(ids.contains) == true }
    }

    /// Each speaker of a space that answers, as loud as it is now.
    func volumes(in space: MusicSpace.Kind) -> [MediaPlayer.ID: Double] {
        let levels = speakers(in: space).filter { $0.state != .unreachable }.map { ($0.id, $0.volume ?? 0.2) }
        return Dictionary(uniqueKeysWithValues: levels)
    }

    /// The smallest space that has all of a favorite's rooms.
    func space(of favorite: Favorite) -> MusicSpace.Kind? {
        let rooms = Set(speakers.map(\.id)).intersection(favorite.volumes.keys)
        guard !rooms.isEmpty else { return nil }
        return musicSpaces.first { rooms.isSubset(of: speakers(in: $0).map(\.id)) }
    }
}
