extension House {
    /// Rooms that no finished picture shows from this angle, such as the Porch. They need another way in.
    func hiddenRooms(from angle: HouseAngle) -> [Room] {
        picturedFloors.flatMap { floor in
            guard let scene = FloorScene.showing(floor, from: angle) else { return [Room]() }
            return floor.rooms.filter { !scene.shows($0) }
        }
    }

    /// With the rooms in the floor's picture whose lights belong to another floor.
    func rooms(on floor: Floor) -> [Room] {
        floor.rooms + (FloorScene.showing(floor)?.borrowedRooms(in: self, on: floor) ?? [])
    }

    /// The floor with this id, or the main one when there is none.
    func picturedFloor(_ id: Floor.ID?) -> Floor? {
        let floors = picturedFloors
        return floors.first { $0.id == id } ?? floors.first { FloorScene.showing($0)?.isMain == true }
            ?? floors.first { $0.name.localizedCaseInsensitiveContains("main") } ?? floors.first
    }

    /// The floors to page through. The garden shows in the picture of a floor that has more rooms in it, so it goes with
    /// that floor instead of being one of its own.
    var picturedFloors: [Floor] {
        let scenes = floors.map { FloorScene.showing($0) }
        let known = zip(floors, scenes).map { floor, scene in floor.rooms.count { scene?.shows($0) == true } }
        let hosts = floors.indices.map { guest in
            floors.indices.first { scenes[$0] != nil && scenes[$0] == scenes[guest] && known[$0] > known[guest] }
        }
        return floors.indices.filter { hosts[$0] == nil }.map { index in
            let guests = floors.indices.filter { hosts[$0] == index }
            return Floor(id: floors[index].id, name: floors[index].name, rooms: floors[index].rooms + guests.flatMap { floors[$0].rooms })
        }
    }
}
