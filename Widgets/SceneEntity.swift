import AppIntents

/// A scene to pick when setting up a widget or control.
struct SceneEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Scene"
    static let defaultQuery = SceneQuery()

    let id: HouseScene.ID
    let name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
    var symbol: String { HouseScene(id: id, name: name).symbol }
}
