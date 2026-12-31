/// What a room has besides its lights, scenes and fans.
extension House {
    func climate(in room: Room) -> [Climate] {
        climate.filter { $0.room == room.id }
    }

    /// The theatre's own devices are left out, because they are on its page.
    func screens(in room: Room) -> [MediaPlayer] {
        screens.filter { $0.room == room.id }
    }

    func speakers(in room: Room) -> [MediaPlayer] {
        speakers.filter { $0.room == room.id }
    }

    /// How warm the air is. A heated floor only knows how warm the floor is, so it doesn't count.
    func temperature(in room: Room) -> Double? {
        climate(in: room).first { $0.kind != .floor && $0.current != nil }?.current
            ?? room.fans.compactMap(\.heater?.current).first
    }

    /// How warm it is by the main thermostat.
    var temperature: Double? { climate.first { $0.kind == .thermostat }?.current }

    /// Every TV outside the theatre.
    var screens: [MediaPlayer] {
        let theatre = (theatre?.deviceIDs ?? []) + [theatre?.console?.id].compactMap { $0 }
        return players.filter { $0.kind != .speaker && !theatre.contains($0.id) }
    }
}
