/// How Home Assistant organizes the house: its floors, areas, devices and entities.
struct Registry: Sendable {
    struct Floor: Decodable, Sendable {
        let floor_id: String
        let name: String
        let level: Int?
    }

    struct Area: Decodable, Sendable {
        let area_id: String
        let name: String
        let floor_id: String?
    }

    struct Device: Decodable, Sendable {
        let id: String
        let name: String?
        let name_by_user: String?
        let area_id: String?
    }

    struct Entity: Decodable, Sendable {
        let entity_id: String
        let name: String?
        let original_name: String?
        let device_id: String?
        let area_id: String?
        let hidden_by: String?
        let entity_category: String?
        let platform: String?
        /// What its integration calls this kind of entity. It stays the same when someone renames the entity.
        var translation_key: String?

        var domain: Substring { entity_id.prefix { $0 != "." } }

        /// Home Assistant sends an empty name for something that goes by its device's name, as Lutron lights do.
        var ownName: String? { [name, original_name].compactMap(\.self).first { !$0.isEmpty } }
    }

    let floors: [Floor]
    let areas: [Area]
    let devices: [Device]
    let entities: [Entity]
}
