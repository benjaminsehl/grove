import Foundation

/// How Home Assistant lists devices: one entry for each integration that knows it, each with its entities.
struct DeviceRegistry: Sendable {
    struct Entry: Decodable, Sendable {
        let id: String
        let name: String?
        let name_by_user: String?
        let area_id: String?
        let config_entry_id: String?
        let entry_type: String?
        let disabled_by: String?
        /// Its network addresses and the like, as pairs. Devices with parts leave it out for each part.
        let connections: [[String]]?
        let parent_device_id: String?

        var givenName: String { [name_by_user, name].compactMap(\.self).first { !$0.isEmpty } ?? "" }
    }

    struct Entity: Decodable, Sendable {
        let entity_id: String
        let name: String?
        let device_id: String?
        let area_id: String?
        let hidden_by: String?
        let disabled_by: String?
        let entity_category: String?

        var domain: Substring { entity_id.prefix { $0 != "." } }
        /// Whether it's what the device is for, and not a setting or a detail.
        var isMain: Bool { entity_category == nil && hidden_by == nil }
    }

    /// What an integration was set up with. It can hold one device or a whole bridge of them.
    struct ConfigEntry: Decodable, Sendable {
        let entry_id: String
        let domain: String
        let title: String
        let source: String?
        let supports_reconfigure: Bool?
        let supports_remove_device: Bool?
    }

    struct ListedState: Decodable, Sendable {
        let entity_id: String
        let state: String
        let attributes: [String: JSONValue]
    }

    /// Integrations that take a new address when the same device is added again.
    private static let addedAgain: Set<String> = ["jvc_projector"]
    /// In percent. Only batteries that run a device count: a phone's or a car's isn't a detail of it but what it reports.
    private static let lowBattery = 15.0

    let devices: [Entry]
    let entities: [Entity]
    let configEntries: [ConfigEntry]
    let states: [ListedState]

    /// The entries for each device. One TV can be known to two integrations. Two lamps with the same name in one
    /// integration are two lamps.
    var groups: [[Entry]] {
        var groups: [[Entry]] = []
        for device in devices where device.entry_type != "service" && device.disabled_by == nil && !device.givenName.isEmpty {
            if let index = groups.firstIndex(where: { isSame(device, as: $0) }) {
                groups[index].append(device)
            } else {
                groups.append([device])
            }
        }
        return groups
    }

    func group(of id: HomeDevice.ID) -> [Entry] { groups.first { $0[0].id == id } ?? [] }

    private func isSame(_ device: Entry, as group: [Entry]) -> Bool {
        guard !group.contains(where: { $0.config_entry_id == device.config_entry_id }) else { return false }
        return group.contains { other in
            let shared = Set(other.connections ?? []).intersection(device.connections ?? [])
            let hasSameName = other.givenName.lowercased() == device.givenName.lowercased() && room(of: other) == room(of: device)
            return !shared.isEmpty || hasSameName && domain(of: other) != domain(of: device)
        }
    }

    func room(of device: Entry) -> String? {
        if let area = device.area_id { return area }
        let areas = Set(entities(of: device).filter(\.isMain).compactMap(\.area_id))
        return areas.count == 1 ? areas.first : nil
    }

    func entities(of device: Entry) -> [Entity] {
        entities.filter { $0.device_id == device.id && $0.disabled_by == nil }
    }

    func configEntry(of device: Entry) -> ConfigEntry? {
        configEntries.first { $0.entry_id == device.config_entry_id }
    }

    private func domain(of device: Entry) -> String? { configEntry(of: device)?.domain }

    /// Whether nothing else would go with it.
    func isAlone(_ device: Entry) -> Bool {
        devices.filter { $0.config_entry_id == device.config_entry_id && $0.entry_type != "service" }.count == 1
    }

    // MARK: What the page shows

    /// `signIns` are the setups that wait for someone to sign in again, by config entry. `kinds` are the names of integrations.
    func list(signIns: [String: Setup.ID] = [:], kinds: [String: String] = [:]) -> [HomeDevice] {
        let states = Dictionary(states.map { ($0.entity_id, $0) }) { first, _ in first }
        return groups.map { group in
            let entities = group.flatMap(entities(of:))
            let configEntries = group.compactMap(configEntry(of:))
            return HomeDevice(
                id: group[0].id, name: group[0].givenName, room: group.compactMap(room(of:)).first,
                kind: Self.kind(of: entities, from: configEntries, states),
                trouble: configEntries.compactMap { signIns[$0.entry_id] }.first.map(HomeDevice.Trouble.signIn)
                    ?? trouble(with: entities, states),
                camera: entities.first { $0.domain == "camera" && $0.isMain }?.entity_id,
                links: configEntries.compactMap { Self.link(to: $0, kinds) },
                canRetry: group.allSatisfy(isAlone), canRemove: group.allSatisfy(canRemove)
            )
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func canRemove(_ device: Entry) -> Bool {
        isAlone(device) || configEntry(of: device)?.supports_remove_device == true
    }

    private static func link(to entry: ConfigEntry, _ kinds: [String: String]) -> HomeDevice.Link? {
        let start: SetupStart? = if entry.supports_reconfigure == true {
            .change(entry: entry.entry_id, kind: entry.domain)
        } else if addedAgain.contains(entry.domain) {
            .addAgain(kind: entry.domain)
        } else {
            nil
        }
        return start.map { HomeDevice.Link(id: entry.entry_id, name: kinds[entry.domain] ?? entry.title, start: $0) }
    }

    private func trouble(with entities: [Entity], _ states: [String: ListedState]) -> HomeDevice.Trouble? {
        let known = entities.compactMap { states[$0.entity_id] }
        if !known.isEmpty, known.allSatisfy({ $0.state == "unavailable" }) { return .offline }
        for entity in entities where entity.entity_category == "diagnostic" {
            guard let state = states[entity.entity_id], state.attributes["device_class"] == "battery" else { continue }
            if entity.domain == "binary_sensor", state.state == "on" { return .battery(nil) }
            if entity.domain == "sensor", let level = Double(state.state), level <= Self.lowBattery { return .battery(Int(level)) }
        }
        return nil
    }

    private static func kind(
        of entities: [Entity], from configEntries: [ConfigEntry], _ states: [String: ListedState]
    ) -> HomeDevice.Kind {
        if configEntries.contains(where: { $0.domain == "jvc_projector" }) { return .projector }
        let main = entities.filter(\.isMain)
        func has(_ domain: Substring) -> Bool { main.contains { $0.domain == domain } }
        if has("camera") { return .camera }
        if has("lock") { return .lock }
        if let player = main.first(where: { $0.domain == "media_player" }) {
            return switch states[player.entity_id]?.attributes["device_class"]?.string {
            case "tv": .tv
            case "projector": .projector
            default: .speaker
            }
        }
        // A fan can warm the air, and an oven has a light, so what says most comes first.
        if has("fan") { return .fan }
        if has("climate") || has("water_heater") { return .climate }
        if has("cover") { return .cover }
        if has("light") { return .light }
        if configEntries.contains(where: { ["home_connect", "lg_thinq"].contains($0.domain) }) { return .appliance }
        return has("binary_sensor") || has("sensor") ? .sensor : .other
    }
}
