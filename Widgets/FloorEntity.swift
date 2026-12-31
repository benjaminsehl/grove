import AppIntents

/// A floor to pick when setting up the house widget.
struct FloorEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Floor"
    static let defaultQuery = FloorQuery()

    let id: Floor.ID
    let name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}
