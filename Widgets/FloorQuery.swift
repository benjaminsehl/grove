import AppIntents

struct FloorQuery: EntityQuery {
    func entities(for ids: [Floor.ID]) async throws -> [FloorEntity] {
        try await suggestedEntities().filter { ids.contains($0.id) }
    }

    func suggestedEntities() async throws -> [FloorEntity] {
        guard let house = WidgetHouse().known, let plans = FloorPlans.house else { return [] }
        return plans.floors(of: house).map { FloorEntity(id: $0.id, name: $0.name) }
    }
}
