/// One row of what a drawer has for a room, below all its lights together.
enum RoomFeature: Equatable, Sendable, Identifiable {
    /// One or two lights, next to each other.
    case lights([Light])
    case scenes([HouseScene])
    case theatre(Theatre)
    case screen(MediaPlayer)
    /// What a speaker plays.
    case song(MediaPlayer)
    /// A speaker with its volume.
    case speaker(MediaPlayer)
    case fan(Fan)
    case heater(Climate)
    case thermostat(Climate)
    case camera(Camera)

    var id: String {
        switch self {
        case .lights(let lights): "lights \(lights.first?.id ?? "")"
        case .scenes: "scenes"
        case .theatre: "theatre"
        case .screen(let player), .song(let player), .speaker(let player): player.id
        case .fan(let fan): fan.id
        case .heater(let climate), .thermostat(let climate): climate.id
        case .camera(let camera): camera.id
        }
    }
}

extension House {
    /// What a room has, with what is used most first. A single light is left out, because the room's own row is that light.
    /// - Parameter includesAll: for the room's own page. Otherwise a speaker only shows with a song, and the thermostat and
    /// the cameras are left to their tabs.
    func features(of room: Room, includesAll: Bool = false) -> [RoomFeature] {
        let lights = room.lights.count > 1 ? room.lights : []
        let pairs = stride(from: 0, to: lights.count, by: 2).map { RoomFeature.lights(Array(lights[$0..<min($0 + 2, lights.count)])) }
        let scenes: [RoomFeature] = room.scenes.isEmpty ? [] : [.scenes(room.scenes)]
        let theatre = theatre.flatMap { $0.streamer?.room == room.id ? RoomFeature.theatre($0) : nil }
        let speakers = speakers(in: room), climate = climate(in: room)
        let sound = includesAll
            ? speakers.map(RoomFeature.speaker)
            : speakers.filter { $0.state != .unreachable && leader(of: $0).title != nil }.map(RoomFeature.song)
        let known = pairs + scenes + [theatre].compactMap(\.self) + screens(in: room).map(RoomFeature.screen) + sound
            + room.fans.map(RoomFeature.fan) + climate.filter { $0.kind != .thermostat }.map(RoomFeature.heater)
        guard includesAll else { return known }
        return known + climate.filter { $0.kind == .thermostat }.map(RoomFeature.thermostat)
            + cameras.filter { $0.room == room.id }.map(RoomFeature.camera)
    }

    /// The speaker that has the song. A group plays and pauses together.
    func leader(of speaker: MediaPlayer) -> MediaPlayer { leaders.first { $0.id == speaker.leader } ?? speaker }
}
