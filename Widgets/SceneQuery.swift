import AppIntents

struct SceneQuery: EntityQuery {
    func entities(for ids: [HouseScene.ID]) async throws -> [SceneEntity] {
        let house = WidgetHouse().known
        return ids.compactMap { id in house?.scene(id).map { SceneEntity(id: id, name: $0.name) } }
    }

    func suggestedEntities() async throws -> [SceneEntity] {
        (WidgetHouse().known?.allScenes ?? []).map { SceneEntity(id: $0.id, name: $0.name) }
    }
}
