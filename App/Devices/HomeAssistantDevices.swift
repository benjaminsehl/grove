import Foundation

/// Manages devices in Home Assistant. Only an administrator's token may.
struct HomeAssistantDevices: DeviceService {
    private struct Flow: Decodable {
        struct Context: Decodable {
            let source: String
            let entry_id: String?
            let title_placeholders: [String: JSONValue]?
        }

        let flow_id: String
        let handler: String
        let context: Context
    }

    private struct Area: Decodable {
        let area_id: String
        let name: String
    }

    private struct Texts: Decodable {
        let resources: [String: String]
    }

    private struct Descriptions: Decodable {
        struct Group: Decodable {
            let integration: [String: Description]
        }

        /// An integration, or a brand with a few of them.
        struct Description: Decodable {
            let name: String?
            let config_flow: Bool?
            let integrations: [String: Description]?
        }

        let core: Group
        let custom: Group
    }

    private static let flows = "api/config/config_entries/flow"
    private static let entries = "api/config/config_entries/entry"
    /// How many seconds a device may take to answer while it is set up.
    private static let patience: TimeInterval = 60

    let server: Server

    // MARK: Reading

    func list() async throws -> DeviceList {
        try await connected { socket in
            async let areas: [Area] = socket.fetch(["type": "config/area_registry/list"])
            let registry = try await registry(from: socket)
            let flows = try await flows(from: socket)
            let words = try await words(for: Set(flows.map(\.handler) + registry.configEntries.map(\.domain)), from: socket)
            let signIns = flows.filter { $0.context.source == "reauth" }.compactMap { flow in flow.context.entry_id.map { ($0, flow.flow_id) } }
            let found = flows.filter { $0.context.source != "reauth" }.map { flow in
                let values = (flow.context.title_placeholders ?? [:]).texts
                return FoundDevice(
                    id: flow.flow_id, name: words[flow.handler]?.foundName(values) ?? flow.handler,
                    isCamera: values["category"]?.localizedCaseInsensitiveContains("camera") ?? false
                )
            }
            return DeviceList(
                devices: registry.list(signIns: Dictionary(signIns) { first, _ in first }, kinds: words.mapValues(\.title)),
                found: found.sorted { $0.name < $1.name },
                rooms: try await areas.map { DeviceRoom(id: $0.area_id, name: $0.name) }.sorted { $0.name < $1.name }
            )
        }
    }

    func news() -> AsyncStream<Void> {
        // One look covers everything that came up while the last one was busy.
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let task = Task {
                try? await connected { socket in
                    let pulse = Task { await socket.keepAlive() }
                    defer { pulse.cancel() }
                    for try await _ in try await socket.subscribe(["type": "config_entries/flow/subscribe"], to: JSONValue.self) {
                        continuation.yield()
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func kinds() async throws -> [DeviceKind] {
        try await connected { socket in
            async let used: [DeviceRegistry.ConfigEntry] = socket.fetch(["type": "config_entries/get"])
            let all: Descriptions = try await socket.fetch(["type": "integration/descriptions"])
            var names: [String: String] = [:]
            for (id, description) in all.core.integration.merging(all.custom.integration, uniquingKeysWith: { $1 }) {
                if description.config_flow == true { names[id] = description.name ?? id }
                for (part, details) in description.integrations ?? [:] where details.config_flow == true {
                    names[part] = details.name ?? description.name ?? part
                }
            }
            let mine = Set(try await used.map(\.domain))
            return names.map { DeviceKind(id: $0.key, name: $0.value, isUsed: mine.contains($0.key)) }
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    func devices(addedAs entry: String) async throws -> [HomeDevice] {
        try await connected { socket in
            // Home Assistant can still be reading the device when the setup says that it is done.
            for _ in 0..<20 {
                let registry = try await registry(from: socket)
                let ids = Set(registry.devices.filter { $0.config_entry_id == entry }.map(\.id))
                let added = registry.groups.filter { group in group.contains { ids.contains($0.id) } }.map { $0[0].id }
                if !added.isEmpty { return registry.list().filter { added.contains($0.id) } }
                try await Task.sleep(for: .milliseconds(500))
            }
            return []
        }
    }

    func picture(of camera: String) async throws -> Data {
        try await connected { try await web(for: $0).get("api/camera_proxy/\(camera)", []) }
    }

    // MARK: Setups

    func begin(_ start: SetupStart) async throws -> SetupStep {
        try await connected { socket in
            let web = web(for: socket)
            let data = switch start {
            case .waiting(let id): try await web.get("\(Self.flows)/\(id)", [], patience: Self.patience)
            case .add(let kind), .addAgain(let kind): try await web.post(Self.flows, ["handler": .string(kind)])
            case .change(let entry, let kind): try await web.post(Self.flows, ["handler": .string(kind), "entry_id": .string(entry)])
            }
            return try await step(from: data, socket)
        }
    }

    func answer(_ step: SetupStep, with values: [String: JSONValue]) async throws -> SetupStep {
        try await connected { socket in
            try await self.step(from: try await web(for: socket).post("\(Self.flows)/\(step.id)", values, patience: Self.patience), socket)
        }
    }

    func latest(of step: SetupStep) async throws -> SetupStep {
        try await begin(.waiting(step.id))
    }

    func cancel(_ step: SetupStep) async {
        try? await connected { try await web(for: $0).delete("\(Self.flows)/\(step.id)") }
    }

    private func step(from data: Data, _ socket: HomeAssistantSocket) async throws -> SetupStep {
        let answer = try JSONDecoder().decode(SetupAnswer.self, from: data)
        let words = try await words(for: [answer.handler], from: socket)
        return answer.step(in: words[answer.handler] ?? SetupWords(kind: answer.handler, texts: [:]))
    }

    // MARK: Changes

    func rename(_ device: HomeDevice, to name: String) async throws {
        try await changing(device) { registry, group, socket in
            for part in group {
                try await socket.run(["type": "config/device_registry/update", "device_id": .string(part.id), "name_by_user": .string(name)])
                // The app calls a light by its own name if it has one, so that has to follow. More than one keep theirs.
                let named = registry.entities(of: part).filter { $0.isMain && $0.name?.isEmpty == false }
                guard named.count == 1, named[0].name == device.name else { continue }
                try await socket.run([
                    "type": "config/entity_registry/update", "entity_id": .string(named[0].entity_id), "name": .string(name),
                ])
            }
        }
    }

    func move(_ device: HomeDevice, to room: DeviceRoom.ID) async throws {
        try await changing(device) { registry, group, socket in
            for part in group {
                try await socket.run(["type": "config/device_registry/update", "device_id": .string(part.id), "area_id": .string(room)])
                // One that was put in the old room by itself would stay behind.
                for entity in registry.entities(of: part) where entity.area_id != nil && entity.area_id == device.room {
                    try await socket.run([
                        "type": "config/entity_registry/update", "entity_id": .string(entity.entity_id), "area_id": .null,
                    ])
                }
            }
        }
    }

    func retry(_ device: HomeDevice) async throws {
        try await changing(device) { registry, group, socket in
            for entry in group.compactMap(\.config_entry_id) {
                try await web(for: socket).post("\(Self.entries)/\(entry)/reload", [:])
            }
        }
    }

    func remove(_ device: HomeDevice) async throws {
        try await changing(device) { registry, group, socket in
            for part in group {
                if registry.isAlone(part), let entry = part.config_entry_id {
                    try await web(for: socket).delete("\(Self.entries)/\(entry)")
                } else {
                    // The integration can still refuse, as a bridge does while the device is paired with it.
                    try await socket.run(["type": "config/device_registry/remove", "device_id": .string(part.id)])
                }
            }
        }
    }

    func hide(_ found: FoundDevice) async throws {
        try await connected {
            try await $0.run(["type": "config_entries/ignore_flow", "flow_id": .string(found.id), "title": .string(found.name)])
        }
    }

    // MARK: Connection

    private func connected<Result: Sendable>(_ work: (HomeAssistantSocket) async throws -> Result) async throws -> Result {
        let socket = try await HomeAssistantSocket.open(server)
        defer { socket.close() }
        return try await withTaskCancellationHandler {
            try await work(socket)
        } onCancel: {
            socket.close()
        }
    }

    /// Works on what Home Assistant has now, because the list on the screen can be old.
    private func changing(
        _ device: HomeDevice, _ work: (DeviceRegistry, [DeviceRegistry.Entry], HomeAssistantSocket) async throws -> Void
    ) async throws {
        try await connected { socket in
            let registry = try await registry(from: socket)
            let group = registry.group(of: device.id)
            guard !group.isEmpty else { throw HomeAssistantError.commandFailed("Home Assistant doesn’t have it any more.") }
            try await work(registry, group, socket)
        }
    }

    private func web(for socket: HomeAssistantSocket) -> HomeAssistantWeb {
        HomeAssistantWeb(address: Server.webURL(for: socket.url) ?? server.url, token: server.token)
    }

    private func registry(from socket: HomeAssistantSocket) async throws -> DeviceRegistry {
        async let devices: [DeviceRegistry.Entry] = socket.fetch(["type": "config/device_registry/list"])
        async let entities: [DeviceRegistry.Entity] = socket.fetch(["type": "config/entity_registry/list"])
        async let entries: [DeviceRegistry.ConfigEntry] = socket.fetch(["type": "config_entries/get"])
        async let states: [DeviceRegistry.ListedState] = socket.fetch(["type": "get_states"])
        return try await DeviceRegistry(devices: devices, entities: entities, configEntries: entries, states: states)
    }

    private func flows(from socket: HomeAssistantSocket) async throws -> [Flow] {
        do {
            return try await socket.fetch(["type": "config_entries/flow/progress"])
        } catch HomeAssistantError.commandFailed {
            // Someone who isn't an administrator can still see the devices.
            return []
        }
    }

    private func words(for kinds: Set<String>, from socket: HomeAssistantSocket) async throws -> [String: SetupWords] {
        var texts: [String: String] = [:]
        for category in ["title", "config", "selector"] {
            let found: Texts = try await socket.fetch([
                "type": "frontend/get_translations", "language": "en", "category": .string(category),
                // Setups that sign in on the web share some of their texts.
                "integration": .strings(kinds.sorted() + ["homeassistant"]),
            ])
            texts.merge(found.resources) { $1 }
        }
        return Dictionary(uniqueKeysWithValues: kinds.map { ($0, SetupWords(kind: $0, texts: texts)) })
    }
}
