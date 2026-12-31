/// A device that isn't answering, and where to look for it.
struct OfflineDevice: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    /// Its room, or what kind of device it is when its name already says the room.
    let place: String
}

extension House {
    /// Doors, cameras, lights and fans room by room, then heating, then speakers, TVs and the projector.
    var offlineDevices: [OfflineDevice] {
        let lightsAndFans = rooms.flatMap { room in
            room.lights.filter { $0.state == .unreachable }.map { OfflineDevice(id: $0.id, name: $0.name, place: room.name) }
                + room.fans.filter { $0.state == .unreachable }.map { OfflineDevice(id: $0.id, name: $0.name, place: room.name) }
        }
        let heating = climate.filter { $0.setting == nil }.map { OfflineDevice(id: $0.id, name: $0.name, place: $0.kind.name) }
        let media = players.filter { $0.state == .unreachable }.map { OfflineDevice(id: $0.id, name: $0.name, place: $0.kind.name) }
        let doors = doors.filter { $0.state == .unreachable }.map { OfflineDevice(id: $0.id, name: $0.name, place: "Lock") }
        let cameras = cameras.filter { !$0.isReachable }.map { OfflineDevice(id: $0.id, name: $0.name, place: "Camera") }
        let projectors = [projector].compactMap { $0 }.filter { $0.state == .unreachable }
            .map { OfflineDevice(id: $0.id, name: "Projector", place: "Theatre") }
        return doors + cameras + lightsAndFans + heating + media + projectors
    }
}

extension Climate.Kind {
    /// What to call it where its room is already clear.
    var name: String {
        switch self {
        case .thermostat: "Thermostat"
        case .floor: "Floor heat"
        case .baseboard: "Baseboard"
        case .fan: "Fan heat"
        }
    }
}

private extension MediaPlayer.Kind {
    var name: String {
        switch self {
        case .speaker: "Speaker"
        case .tv: "TV"
        case .receiver: "Receiver"
        case .streamer: "Streaming box"
        case .console: "Games console"
        }
    }
}
