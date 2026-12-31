import Foundation

/// Adds a Matter device to Home Assistant, for Apple's setup sheet. The sheet runs in an extension, away from the app.
actor MatterHouse {
    private struct Area: Decodable {
        let area_id: String
        let name: String
    }

    struct Entry: Decodable, Sendable {
        let id: String
        /// The bridge it hangs on.
        let via_device_id: String?
    }

    private let server: Server
    private var added: Entry?

    init(server: Server) {
        self.server = server
    }

    func rooms() async throws -> [DeviceRoom] {
        try await connected { try await areas(from: $0) }
    }

    /// Takes as long as the device needs to join, which can be a minute or more.
    func add(_ code: String) async throws {
        added = try await connected { socket in
            let pulse = Task { await socket.keepAlive() }
            defer { pulse.cancel() }
            let known = Set(try await devices(from: socket).map(\.id))
            try await socket.run(["type": "matter/commission", "code": .string(code)])
            // Home Assistant can still be reading the device when it says that it is done.
            for _ in 0..<20 {
                if let device = Self.main(of: try await devices(from: socket).filter { !known.contains($0.id) }) { return device }
                try await Task.sleep(for: .milliseconds(500))
            }
            return nil
        }
    }

    func name(_ name: String, in room: String?) async throws {
        guard let added else { return }
        try await connected { socket in
            var change: HomeAssistantSocket.Command = [
                "type": "config/device_registry/update", "device_id": .string(added.id), "name_by_user": .string(name),
            ]
            if let area = try await areas(from: socket).first(where: { $0.name == room }) { change["area_id"] = .string(area.id) }
            try await socket.run(change)
        }
    }

    /// A bridge comes with everything on it, and the name is for the bridge.
    static func main(of devices: [Entry]) -> Entry? {
        devices.first { $0.via_device_id == nil } ?? devices.first
    }

    private func areas(from socket: HomeAssistantSocket) async throws -> [DeviceRoom] {
        let areas: [Area] = try await socket.fetch(["type": "config/area_registry/list"])
        return areas.map { DeviceRoom(id: $0.area_id, name: $0.name) }.sorted { $0.name < $1.name }
    }

    private func devices(from socket: HomeAssistantSocket) async throws -> [Entry] {
        try await socket.fetch(["type": "config/device_registry/list"])
    }

    private func connected<Result: Sendable>(_ work: (HomeAssistantSocket) async throws -> Result) async throws -> Result {
        let socket = try await HomeAssistantSocket.open(server)
        defer { socket.close() }
        return try await work(socket)
    }
}
