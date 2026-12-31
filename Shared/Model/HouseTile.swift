/// One button on a widget: a room's lights, or a scene.
enum HouseTile: Identifiable, Equatable, Sendable {
    case room(Room)
    case scene(HouseScene)

    var id: String {
        switch self {
        case .room(let room): "room.\(room.id)"
        case .scene(let scene): "scene.\(scene.id)"
        }
    }
}

extension House {
    var roomsWithLights: [Room] { rooms.filter { !$0.lights.isEmpty } }
    /// The scenes for the whole house, then the ones for a single room.
    var allScenes: [HouseScene] { scenes + rooms.flatMap(\.scenes) }

    /// The chosen rooms and scenes that this house still has. With nothing chosen, the everyday scenes and some rooms.
    func tiles(rooms chosenRooms: [Room.ID], scenes chosenScenes: [HouseScene.ID], limit: Int) -> [HouseTile] {
        let tiles: [HouseTile]
        if chosenRooms.isEmpty, chosenScenes.isEmpty {
            let scenes = everydayScenes.prefix(limit)
            tiles = roomsWithLights.prefix(limit - scenes.count).map(HouseTile.room) + scenes.map(HouseTile.scene)
        } else {
            tiles = chosenRooms.compactMap { room($0) }.map(HouseTile.room)
                + chosenScenes.compactMap { scene($0) }.map(HouseTile.scene)
        }
        return Array(tiles.prefix(limit))
    }
}
