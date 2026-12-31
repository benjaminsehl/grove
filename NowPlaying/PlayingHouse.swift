import Foundation

/// Reaches the house for one button at a time. The extension only runs for a moment, so it keeps no connection.
struct PlayingHouse: Sendable {
    /// How long a player gets to say what a button did.
    private static let settling = Duration.seconds(1)

    /// iOS can keep an extension from the network at home, so the address from anywhere goes first.
    private let server = ServerKeychain().load()?.awayFirst

    func perform(_ commands: [HouseCommand]) async throws {
        let socket = try await open()
        defer { socket.close() }
        for command in commands { try await socket.run(command.serviceCall) }
    }

    /// Returns the player as it is afterwards.
    func perform(_ commands: [HouseCommand], reading player: MediaPlayer) async throws -> MediaPlayer {
        let socket = try await open()
        defer { socket.close() }
        for command in commands { try await socket.run(command.serviceCall) }
        try await Task.sleep(for: Self.settling)
        let updates = try await socket.subscribe(
            ["type": "subscribe_entities", "entity_ids": .strings([player.id])], to: EntityUpdate.self
        )
        var states: [String: EntityState] = [:]
        for try await update in updates {
            update.apply(to: &states)
            break
        }
        guard let state = states[player.id] else { throw HomeAssistantError.notConnected }
        var latest = player.reading(state)
        latest.artwork = latest.artwork.flatMap {
            URL(string: $0.relativeString, relativeTo: Server.webURL(for: socket.url))?.absoluteURL
        }
        return latest
    }

    /// A cover from the house comes from the address at home when the app found it there.
    func picture(at url: URL) async throws -> Data {
        guard let server else { throw HomeAssistantError.notConnected }
        return try await URLSession.shared.data(from: server.reachable(url)).0
    }

    private func open() async throws -> HomeAssistantSocket {
        guard let server else { throw HomeAssistantError.notConnected }
        return try await HomeAssistantSocket.open(server)
    }
}
