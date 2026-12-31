struct Room: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let name: String
    var lights: [Light]
    var scenes: [HouseScene]
    var fans: [Fan] = []
    /// Whether Home Assistant changes the white of its lights through the day, so the app shouldn't.
    var hasAutomaticWhite: Bool?

    var isLit: Bool { lights.contains(where: \.state.isOn) }
    var reachableLights: [Light] { lights.filter { $0.state != .unreachable } }
    var dimmers: [Light] { reachableLights.filter(\.isDimmable) }

    /// How bright the room is, from 0 to 1: the average of the lights that are on.
    var brightness: Double {
        let lit = lights.filter(\.state.isOn).map { $0.state.brightness ?? 1 }
        return lit.isEmpty ? 0 : lit.reduce(0, +) / Double(lit.count)
    }
}

extension Room {
    /// A room that the house has nothing to control in, so only its name is known.
    init(named name: String) { self.init(id: name, name: name, lights: [], scenes: []) }
}
