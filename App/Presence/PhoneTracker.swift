import Foundation

/// Makes this iPhone say where a person is, through Home Assistant's mobile app integration.
/// https://developers.home-assistant.io/docs/api/native-app-integration
struct PhoneTracker: Sendable {
    struct Person: Decodable, Identifiable, Sendable {
        let id: String
        let name: String
        let device_trackers: [String]
    }

    /// What Home Assistant gets to know about the phone.
    struct Phone: Sendable {
        let id: String
        let model: String
        let system: String
        let appVersion: String

        func details(for name: String) -> [String: JSONValue] {
            [
                "app_version": .string(appVersion), "device_name": .string("Grove on \(name)’s iPhone"),
                // Home Assistant can't load a phone without its version, although it says it's optional.
                "manufacturer": "Apple", "model": .string(model), "os_version": .string(system),
            ]
        }
    }

    private struct People: Decodable {
        let storage: [Person]
    }

    private struct SharedRecorder: Decodable {
        struct Address: Decodable {
            let push: URL?
        }

        let value: Address?
    }

    private struct Registration: Decodable {
        let webhook_id: String
    }

    private struct Entity: Decodable {
        let entity_id: String
        let unique_id: String
        let platform: String
        let config_entry_id: String?
    }

    private struct ListedState: Decodable {
        let entity_id: String
        let attributes: [String: JSONValue]
    }

    private static let integration = "mobile_app"

    let server: Server

    func people() async throws -> [Person] {
        try await connected { try await people(from: $0) }
    }

    /// Adds the phone to Home Assistant. The person goes by it only after `putInUse`.
    func register(_ phone: Phone, for person: Person) async throws -> PhoneRecord {
        try await connected { socket in
            guard let zone = try await states(from: socket).first(where: { $0.entity_id == "zone.home" }),
                  let home = HomeZone(attributes: zone.attributes)
            else { throw HomeAssistantError.commandFailed("Home Assistant doesn’t know where the house is.") }
            let answer = try await web(for: socket).post("api/mobile_app/registrations", phone.details(for: person.name).merging([
                "app_id": .string(Bundle.main.bundleIdentifier ?? "Grove"), "app_name": "Grove", "device_id": .string(phone.id),
                "os_name": "iOS", "supports_encryption": .bool(false),
            ]) { $1 })
            let registration = try JSONDecoder().decode(Registration.self, from: answer)
            guard let entity = try await entities(from: socket).first(where: { $0.unique_id == phone.id }) else {
                throw HomeAssistantError.unexpectedMessage
            }
            try await waitUntilListening(entity.entity_id, socket)
            return PhoneRecord(
                personID: person.id, personName: person.name, entityID: entity.entity_id, webhook: registration.webhook_id,
                zone: home, earlierTrackers: person.device_trackers.filter { $0 != entity.entity_id }
            )
        }
    }

    /// Makes the person go by this phone alone. Another device of theirs that stays at home would keep them there.
    func putInUse(_ record: PhoneRecord) async throws {
        try await connected { socket in
            try await setTrackers([record.entityID], of: record.personID, socket)
            // Home Assistant gave the phone to whoever made the access token.
            for other in try await people(from: socket) where other.id != record.personID && other.device_trackers.contains(record.entityID) {
                try await setTrackers(other.device_trackers.filter { $0 != record.entityID }, of: other.id, socket)
            }
        }
    }

    /// Goes back to what said where the person is before, and removes the phone.
    func remove(_ record: PhoneRecord) async throws {
        try await connected { socket in
            if record.isInUse { try await setTrackers(record.earlierTrackers, of: record.personID, socket) }
            let entity = try await entities(from: socket).first { $0.entity_id == record.entityID }
            guard let entry = entity?.config_entry_id else { return }
            try await web(for: socket).delete("api/config/config_entries/entry/\(entry)")
        }
    }

    /// Where the house takes a phone's messages, at home and away.
    func doors(for webhook: String) -> [URL] {
        addresses.map { $0.appending(path: "api/webhook/\(webhook)") }
    }

    /// Tells the house through every address at once, because the phone may be changing networks. Hearing it twice is harmless.
    func tell(_ whereabouts: Whereabouts, through webhook: String) async throws {
        try await withThrowingTaskGroup(of: Bool.self) { group in
            for address in addresses {
                group.addTask {
                    let answer = try? await HomeAssistantWeb(address: address, token: server.token)
                        .post("api/webhook/\(webhook)", whereabouts.message, patience: 6)
                    // A webhook that nothing listens to answers as well, but with nothing in it.
                    return answer?.isEmpty == false
                }
            }
            for try await isHeard in group where isHeard {
                group.cancelAll()
                return
            }
            throw HomeAssistantError.notConnected
        }
    }

    /// Where Home Assistant sends alerts for Grove, or nil while the house has no way to.
    func alertAddress() async throws -> URL? {
        try await connected { socket in
            let recorder: SharedRecorder = try await socket.fetch([
                "type": "frontend/get_system_data", "key": .string(HomeAssistantService.recorderKey),
            ])
            return recorder.value?.push
        }
    }

    /// Lets the house alert the phone. Home Assistant then has a `notify` action for it.
    func takeAlerts(on phone: Phone, of record: PhoneRecord, token: Data, through address: URL) async throws {
        let app: JSONValue = .object([
            "push_token": .string(token.map { String(format: "%02x", $0) }.joined()), "push_url": .string(address.absoluteString),
        ])
        try await connected { socket in
            let answer = try await web(for: socket).post("api/webhook/\(record.webhook)", [
                "type": "update_registration", "data": .object(phone.details(for: record.personName).merging(["app_data": app]) { $1 }),
            ])
            // A webhook that nothing listens to answers as well, but with nothing in it.
            guard !answer.isEmpty else { throw HomeAssistantError.notConnected }
        }
    }

    private var addresses: [URL] { [server.url, server.awayURL].compactMap(\.self) }

    private func connected<Result: Sendable>(_ work: (HomeAssistantSocket) async throws -> Result) async throws -> Result {
        let socket = try await HomeAssistantSocket.open(server)
        defer { socket.close() }
        return try await work(socket)
    }

    private func web(for socket: HomeAssistantSocket) -> HomeAssistantWeb {
        HomeAssistantWeb(address: Server.webURL(for: socket.url) ?? server.url, token: server.token)
    }

    private func people(from socket: HomeAssistantSocket) async throws -> [Person] {
        let people: People = try await socket.fetch(["type": "person/list"])
        return people.storage
    }

    private func states(from socket: HomeAssistantSocket) async throws -> [ListedState] {
        try await socket.fetch(["type": "get_states"])
    }

    private func entities(from socket: HomeAssistantSocket) async throws -> [Entity] {
        let entities: [Entity] = try await socket.fetch(["type": "config/entity_registry/list"])
        return entities.filter { $0.platform == Self.integration && $0.entity_id.hasPrefix("device_tracker.") }
    }

    private func setTrackers(_ trackers: [String], of person: String, _ socket: HomeAssistantSocket) async throws {
        try await socket.run(["type": "person/update", "person_id": .string(person), "device_trackers": .strings(trackers)])
    }

    /// A message that comes before Home Assistant has set up the phone would be lost.
    private func waitUntilListening(_ entity: String, _ socket: HomeAssistantSocket) async throws {
        for _ in 0..<20 {
            if try await states(from: socket).contains(where: { $0.entity_id == entity }) { return }
            try await Task.sleep(for: .milliseconds(250))
        }
        throw HomeAssistantError.commandFailed("Home Assistant added this iPhone, but isn’t listening to it.")
    }
}
