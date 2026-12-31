/// The place one scan covers.
nonisolated struct Place: Codable, Hashable, Sendable {
    static let outside = "Outside"
    static let attic = "Attic"

    let building: String
    let floor: String
    let room: String
    /// The folder of the one thing in the room this covers, for a walk around a piece of furniture.
    var thing: String?

    /// RoomPlan expects upright walls and a flat ceiling, so it can't be used outside or under a sloped roof.
    var suitsRoomPlan: Bool { floor != Self.outside && floor != Self.attic && thing == nil }
}

nonisolated extension Place: Identifiable {
    var id: Self { self }
}
