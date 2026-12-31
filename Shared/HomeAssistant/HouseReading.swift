/// Says which entities to follow, and what the house looks like once their states are in.
protocol HouseReading: Sendable {
    var entityIDs: [String] { get }
    func house(from states: [String: EntityState]) -> House
}

extension HouseBlueprint: HouseReading {}
