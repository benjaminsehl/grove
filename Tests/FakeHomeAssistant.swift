import Foundation
import Network
@testable import Home

/// A tiny Home Assistant on this machine that speaks the real WebSocket messages.
actor FakeHomeAssistant {
    static let token = "good-token"

    private let listener: NWListener
    private var connection: NWConnection?
    private var subscription: JSONValue = .null
    private var isSilent = false
    private var systemData: [String: JSONValue] = [:]
    /// The subscriptions the app ended.
    private(set) var ended: [JSONValue] = []
    private(set) var serviceCalls: [[String: JSONValue]] = []

    init() throws {
        let parameters = NWParameters.tcp
        parameters.defaultProtocolStack.applicationProtocols.insert(NWProtocolWebSocket.Options(), at: 0)
        // On this address alone, so that the port is never one that another program here answers on.
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
    }

    func start() async throws -> UInt16 {
        listener.newConnectionHandler = { connection in Task { await self.accept(connection) } }
        await withCheckedContinuation { continuation in
            listener.stateUpdateHandler = { if case .ready = $0 { continuation.resume() } }
            listener.start(queue: .global())
        }
        return listener.port?.rawValue ?? 0
    }

    /// Reports a change the way Home Assistant does after a wall switch is pressed.
    func report(_ id: String, state: String) {
        send(["id": subscription, "type": "event", "event": .object(["c": .object([
            id: .object(["+": .object(["s": .string(state)])]),
        ])])])
    }

    func keep(_ value: JSONValue, as key: String) {
        systemData[key] = value
    }

    /// Stays connected but stops answering, like a server on a network the phone has left.
    func fallSilent() {
        isSilent = true
    }

    func drop() {
        connection?.cancel()
    }

    private func accept(_ connection: NWConnection) async {
        self.connection = connection
        connection.start(queue: .global())
        send(["type": "auth_required"])
        while let data = await receive(from: connection) {
            guard let message = try? JSONDecoder().decode([String: JSONValue].self, from: data) else { return }
            answer(message)
        }
    }

    private func receive(from connection: NWConnection) async -> Data? {
        await withCheckedContinuation { continuation in
            connection.receiveMessage { data, _, _, error in
                continuation.resume(returning: error == nil ? data : nil)
            }
        }
    }

    private func answer(_ message: [String: JSONValue]) {
        guard !isSilent else { return }
        let registry = Fixtures.registry
        switch message["type"]?.string {
        case "auth":
            send(["type": message["access_token"]?.string == Self.token ? "auth_ok" : "auth_invalid"])
        case "config/floor_registry/list":
            reply(message, .array(registry.floors.map {
                .object(["floor_id": .string($0.floor_id), "name": .string($0.name), "level": .number(Double($0.level ?? 0))])
            }))
        case "config/area_registry/list":
            reply(message, .array(registry.areas.map {
                .object(["area_id": .string($0.area_id), "name": .string($0.name), "floor_id": optional($0.floor_id)])
            }))
        case "config/device_registry/list":
            reply(message, .array(registry.devices.map {
                .object(["id": .string($0.id), "name": optional($0.name), "area_id": optional($0.area_id)])
            }))
        case "config/entity_registry/list":
            reply(message, .array(registry.entities.map {
                .object([
                    "entity_id": .string($0.entity_id), "name": optional($0.name), "device_id": optional($0.device_id),
                    "area_id": optional($0.area_id), "hidden_by": optional($0.hidden_by), "platform": optional($0.platform),
                    "labels": .array([]),
                ])
            }))
        case "get_states":
            reply(message, .array(Fixtures.states.map { id, entity in
                .object(["entity_id": .string(id), "state": .string(entity.state), "attributes": .object(entity.attributes)])
            }))
        case "subscribe_entities":
            subscription = message["id"] ?? .null
            reply(message, .null)
            let wanted = Set(message["entity_ids"]?.strings ?? [])
            let added = Fixtures.states.filter { wanted.contains($0.key) }.mapValues { entity in
                JSONValue.object(["s": .string(entity.state), "a": .object(entity.attributes)])
            }
            send(["id": subscription, "type": "event", "event": .object(["a": .object(added)])])
        case "history/history_during_period":
            guard message["significant_changes_only"] == .bool(false) else { return reply(message, .object([:])) }
            let past = Fixtures.pastStates.filter { message["entity_ids"]?.strings?.contains($0.key) ?? false }
            reply(message, .object(past))
        case "camera/stream":
            reply(message, .object(["url": .string("/api/hls/\(message["entity_id"]?.string ?? "")/master_playlist.m3u8")]))
        case "camera/webrtc/offer":
            reply(message, .null)
            for event: [String: JSONValue] in [
                ["type": "session", "session_id": "one"], ["type": "answer", "answer": message["offer"] ?? .null],
                ["type": "candidate", "candidate": .object(["candidate": "candidate:1 1 udp 1 192.0.2.2 5000 typ host"])],
            ] { send(["id": message["id"] ?? .null, "type": "event", "event": .object(event)]) }
        case "unsubscribe_events":
            ended.append(message["subscription"] ?? .null)
            reply(message, .null)
        case "auth/current_user":
            reply(message, .object(["id": "me", "is_admin": .bool(true)]))
        case "frontend/get_system_data":
            reply(message, .object(["value": systemData[message["key"]?.string ?? ""] ?? .null]))
        case "frontend/set_system_data":
            systemData[message["key"]?.string ?? ""] = message["value"]
            reply(message, .null)
        case "ping":
            send(["id": message["id"] ?? .null, "type": "pong"])
        case "call_service":
            serviceCalls.append(message)
            reply(message, .object([:]))
        default:
            send(["id": message["id"] ?? .null, "type": "result", "success": .bool(false), "error": .object(["message": "Unknown command."])])
        }
    }

    private func optional(_ value: String?) -> JSONValue {
        value.map(JSONValue.string) ?? .null
    }

    private func reply(_ message: [String: JSONValue], _ result: JSONValue) {
        send(["id": message["id"] ?? .null, "type": "result", "success": .bool(true), "result": result])
    }

    private func send(_ message: [String: JSONValue]) {
        let context = NWConnection.ContentContext(
            identifier: "message", metadata: [NWProtocolWebSocket.Metadata(opcode: .text)]
        )
        connection?.send(content: try? JSONEncoder().encode(message), contentContext: context, completion: .idempotent)
    }
}
