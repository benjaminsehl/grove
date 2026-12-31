import AppIntents

struct RoomQuery: EntityQuery {
    func entities(for ids: [Room.ID]) async throws -> [RoomEntity] {
        try await suggestedEntities().filter { ids.contains($0.id) }
    }

    func suggestedEntities() async throws -> [RoomEntity] {
        (WidgetHouse().known?.roomsWithLights ?? []).map { RoomEntity(id: $0.id, name: $0.name) }
    }
}
