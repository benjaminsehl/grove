struct Floor: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let name: String
    var rooms: [Room]

    var reachableLights: [Light] { rooms.flatMap(\.reachableLights) }
}
