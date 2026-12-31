import Foundation

/// One message from `subscribe_entities`, which uses one-letter keys and sends only what changed.
struct EntityUpdate: Decodable, Sendable {
    struct Values: Decodable, Sendable {
        let state: String?
        let attributes: [String: JSONValue]?
        /// In seconds since 1970.
        let lastChanged: Double?
        /// Left out when it is the same as `lastChanged`.
        let lastUpdated: Double?

        var reported: Date? { (lastUpdated ?? lastChanged).map(Date.init(timeIntervalSince1970:)) }

        enum CodingKeys: String, CodingKey {
            case state = "s"
            case attributes = "a"
            case lastChanged = "lc"
            case lastUpdated = "lu"
        }
    }

    struct RemovedValues: Decodable, Sendable {
        let attributes: [String]?

        enum CodingKeys: String, CodingKey {
            case attributes = "a"
        }
    }

    struct Change: Decodable, Sendable {
        let set: Values?
        let removed: RemovedValues?

        enum CodingKeys: String, CodingKey {
            case set = "+"
            case removed = "-"
        }
    }

    let added: [String: Values]?
    let changed: [String: Change]?
    let removed: [String]?

    enum CodingKeys: String, CodingKey {
        case added = "a"
        case changed = "c"
        case removed = "r"
    }

    /// Whether it says anything about one of these entities.
    func mentions(_ ids: [String]) -> Bool {
        ids.contains { added?[$0] != nil || changed?[$0] != nil }
    }

    func apply(to states: inout [String: EntityState]) {
        for (id, values) in added ?? [:] {
            states[id] = EntityState(
                state: values.state ?? "unknown", attributes: values.attributes ?? [:],
                lastChanged: values.lastChanged.map(Date.init(timeIntervalSince1970:)), lastUpdated: values.reported
            )
        }
        for (id, change) in changed ?? [:] {
            guard var entity = states[id] else { continue }
            entity.state = change.set?.state ?? entity.state
            entity.lastChanged = change.set?.lastChanged.map(Date.init(timeIntervalSince1970:)) ?? entity.lastChanged
            entity.lastUpdated = change.set?.reported ?? entity.lastUpdated
            entity.attributes.merge(change.set?.attributes ?? [:]) { $1 }
            for key in change.removed?.attributes ?? [] {
                entity.attributes[key] = nil
            }
            states[id] = entity
        }
        for id in removed ?? [] {
            states[id] = nil
        }
    }
}
