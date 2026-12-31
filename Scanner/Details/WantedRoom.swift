import Foundation

/// What to photograph and measure in a room, from `MyHouse/Scanner/Wanted.json`.
nonisolated struct WantedRoom: Codable, Equatable, Sendable {
    var things: [WantedThing] = []
    var measure: [String] = []

    /// The room's own list, or else the parts every room has.
    static func at(_ place: Place) -> WantedRoom {
        lists[[place.building, place.floor, place.room].joined(separator: "/")] ?? lists[place.floor] ?? anyRoom
    }

    static let anyRoom = lists["Any room"] ?? WantedRoom()

    static let lists: [String: WantedRoom] = {
        guard let file = Bundle(for: RoomFile.self).url(forResource: "Wanted", withExtension: "json"),
            let data = try? Data(contentsOf: file)
        else { return [:] }
        return (try? JSONDecoder().decode([String: WantedRoom].self, from: data)) ?? [:]
    }()
}
