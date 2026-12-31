import Foundation

/// The real house, through its Home Assistant server.
actor HomeAssistantService: HouseService {
    private struct SharedValue<Value: Decodable & Sendable>: Decodable, Sendable {
        let value: Value?
    }

    private struct RecorderAddress: Decodable, Sendable {
        let url: URL
    }

    private struct AlarmCode: Decodable, Sendable {
        let code: String
    }

    private struct User: Decodable {
        let is_admin: Bool
    }

    private struct Video: Decodable {
        let url: String
    }

    /// Where Home Assistant keeps what the app shares between everyone.
    private static let mediaKey = "grove_media"
    static let recorderKey = "grove_recorder"
    static let alarmKey = "grove_alarm"

    private struct ListedState: Decodable {
        let entity_id: String
        let state: String
        let attributes: [String: JSONValue]
    }

    private let server: Server
    private let known: House?
    private var socket: HomeAssistantSocket?
    private var isHangingUp = false
    private var blueprint: HouseBlueprint?
    private var recorder: Recorder?
    /// The house as it was last heard from, with its heaters as they were told.
    private var heard: House?

    /// With a known house, follows only its lights instead of reading every device first.
    init(server: Server, known: House? = nil) {
        self.server = server
        self.known = known
    }

    nonisolated func houses() -> AsyncThrowingStream<House, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await follow { continuation.yield($0) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: await wasHungUp() ? CancellationError() : error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func perform(_ command: HouseCommand) async throws {
        guard let socket else { throw HomeAssistantError.notConnected }
        switch command {
        case .arm, .disarm: try await socket.run(command.serviceCall.adding(code: try await alarmCode(from: socket)))
        default: try await socket.run(command.call(in: heard))
        }
        // Otherwise a plan that is switched back on would do nothing until its next change.
        if case .setSchedule(let id, isRunning: true) = command, try await plan(in: id, from: socket) != nil {
            try await follow(id, through: socket)
        }
    }

    /// Everyone who is signed in to Home Assistant can read it. It keeps Apple Home, which doesn't know it, from
    /// turning the alarm on or off.
    private func alarmCode(from socket: HomeAssistantSocket) async throws -> String {
        let shared: SharedValue<AlarmCode> = try await socket.fetch(["type": "frontend/get_system_data", "key": .string(Self.alarmKey)])
        guard let code = shared.value?.code else { throw HomeAssistantError.commandFailed("Home Assistant has no code for the alarm.") }
        return code
    }

    // Async like the one it stands in for. Otherwise Swift prefers the empty one that every house has.
    func hangUp() async {
        guard let socket else { return }
        isHangingUp = true
        socket.close()
    }

    private func wasHungUp() -> Bool {
        defer { isHangingUp = false }
        return isHangingUp
    }

    func temperatures(of id: Climate.ID, since start: Date) async throws -> [TemperatureReading] {
        guard let socket else { throw HomeAssistantError.notConnected }
        return try await socket.past(of: id, since: start).map(\.temperature)
    }

    func place() async throws -> HousePlace {
        guard let socket else { throw HomeAssistantError.notConnected }
        let config: [String: JSONValue] = try await socket.fetch(["type": "get_config"])
        guard let latitude = config["latitude"]?.number, let longitude = config["longitude"]?.number else {
            throw HomeAssistantError.unexpectedMessage
        }
        return HousePlace(latitude: latitude, longitude: longitude)
    }

    func outside(since start: Date) async throws -> OutsideHours {
        guard let socket, let weather = blueprint?.weather else { throw HomeAssistantError.notConnected }
        async let config: [String: JSONValue] = socket.fetch(["type": "get_config"])
        async let past = socket.past(of: weather, since: start)
        async let coming = socket.forecast("hourly", at: weather)
        let hours = try await past.compactMap(\.outside) + coming.compactMap(\.hour)
        guard let latitude = try await config["latitude"]?.number, let longitude = try await config["longitude"]?.number else {
            throw HomeAssistantError.unexpectedMessage
        }
        return OutsideHours(hours, latitude: latitude, longitude: longitude)
    }

    func picture(from id: Camera.ID) async throws -> Data {
        guard let socket, let address = Server.webURL(for: socket.url) else { throw HomeAssistantError.notConnected }
        // Small enough to come quickly when away from home. Home Assistant needs both sides, and keeps the shape.
        return try await HomeAssistantWeb(address: address, token: server.token)
            .get("api/camera_proxy/\(id)", [URLQueryItem(name: "width", value: "1280"), URLQueryItem(name: "height", value: "720")])
    }

    func video(from id: Camera.ID) async throws -> URL {
        guard let socket else { throw HomeAssistantError.notConnected }
        let video: Video = try await socket.fetch(["type": "camera/stream", "entity_id": .string(id)])
        guard let url = URL(string: video.url, relativeTo: Server.webURL(for: socket.url)) else {
            throw HomeAssistantError.unexpectedMessage
        }
        return url.absoluteURL
    }

    func directVideo(from id: Camera.ID, for offer: String) async throws -> AsyncThrowingStream<DirectVideoAnswer, any Error> {
        guard let socket else { throw HomeAssistantError.notConnected }
        let events = try await socket.subscribe(
            ["type": "camera/webrtc/offer", "entity_id": .string(id), "offer": .string(offer)], to: DirectVideoAnswer.Event.self
        )
        let (answers, continuation) = AsyncThrowingStream<DirectVideoAnswer, any Error>.makeStream()
        let task = Task {
            do {
                for try await event in events {
                    if let answer = try DirectVideoAnswer(event) { continuation.yield(answer) }
                }
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
        }
        continuation.onTermination = { _ in task.cancel() }
        return answers
    }

    func games(on id: MediaPlayer.ID) async throws -> [Game] {
        guard let socket else { throw HomeAssistantError.notConnected }
        let found: InstalledGames = try await socket.fetch(InstalledGames.request(for: id))
        return found.games
    }

    func recordings() async throws -> Recordings {
        guard let socket, let blueprint else { throw HomeAssistantError.notConnected }
        let shared: SharedValue<RecorderAddress> = try await socket.fetch([
            "type": "frontend/get_system_data", "key": .string(Self.recorderKey),
        ])
        if shared.value?.url != recorder?.address {
            recorder = shared.value.map { Recorder(address: $0.url, token: server.token) }
        }
        return try await recorder?.recordings(of: blueprint.cameras) ?? Recordings()
    }

    func record(_ id: Camera.ID, as mode: RecordingMode) async throws {
        guard let recorder else { throw HomeAssistantError.notConnected }
        try await recorder.record(id, as: mode)
    }

    func recordedVideo(from id: Camera.ID, during time: DateInterval) async throws -> RecordedVideo {
        guard let recorder else { throw HomeAssistantError.notConnected }
        return try await recorder.video(from: id, during: time)
    }

    func previewFilm(from id: Camera.ID, at date: Date) async throws -> PreviewFilm? {
        try await recorder?.film(from: id, at: date)
    }

    func recording(from id: Camera.ID, during time: DateInterval) async throws -> URL {
        guard let recorder else { throw HomeAssistantError.notConnected }
        return try await recorder.clip(from: id, during: time)
    }

    func naps(on id: Camera.ID, during time: DateInterval) async throws -> NapLog {
        guard let recorder else { throw HomeAssistantError.notConnected }
        return try await recorder.naps(on: id, during: time)
    }

    func correct(_ nap: Nap?, on id: Camera.ID, to time: DateInterval?) async throws {
        guard let recorder else { throw HomeAssistantError.notConnected }
        try await recorder.correct(nap, on: id, to: time)
    }

    func mediaSettings() async throws -> MediaSettings {
        guard let socket else { throw HomeAssistantError.notConnected }
        let shared: SharedValue<MediaSettings> = try await socket.fetch(["type": "frontend/get_system_data", "key": .string(Self.mediaKey)])
        return shared.value ?? MediaSettings()
    }

    func save(_ settings: MediaSettings) async throws {
        guard let socket else { throw HomeAssistantError.notConnected }
        let value = try JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(settings))
        try await socket.run(["type": "frontend/set_system_data", "key": .string(Self.mediaKey), "value": value])
    }

    func canEditMediaSettings() async throws -> Bool {
        guard let socket else { throw HomeAssistantError.notConnected }
        let user: User = try await socket.fetch(["type": "auth/current_user"])
        return user.is_admin
    }

    func save(_ plan: HeatingPlan, for climate: Climate, isFollowed: Bool) async throws {
        guard let socket, let schedule = climate.schedule, let address = Server.webURL(for: socket.url) else {
            throw HomeAssistantError.notConnected
        }
        let automation = PlanAutomation(
            climate: climate.id, name: climate.name, plan: plan, weather: blueprint?.weather,
            people: blueprint?.people ?? [], sensors: blueprint?.presenceSensors ?? [],
            hasEveryoneOutSwitch: blueprint?.hasEveryoneOutSwitch ?? false, leaveScript: blueprint?.leaveScript
        )
        try await HomeAssistantWeb(address: address, token: server.token)
            .post("api/config/automation/config/\(automation.id)", automation.config())
        // Home Assistant answers before it has read the automation again.
        var isRead = false
        for _ in 0..<20 where !isRead {
            isRead = try await self.plan(in: schedule.id, from: socket) == plan
            if !isRead { try await Task.sleep(for: .milliseconds(250)) }
        }
        guard isRead else {
            throw HomeAssistantError.commandFailed("Home Assistant saved the schedule, but hasn’t started using it.")
        }
        if isFollowed, schedule.isRunning { try await follow(schedule.id, through: socket) }
    }

    /// Runs a plan now, instead of at its next change.
    private func follow(_ schedule: String, through socket: HomeAssistantSocket) async throws {
        try await socket.run([
            "type": "call_service", "domain": "automation", "service": "trigger",
            "target": .object(["entity_id": .strings([schedule])]),
        ])
    }

    /// The plan inside an automation, or nil when it has none or can't be read, as by someone who isn't an administrator.
    private func plan(in schedule: String, from socket: HomeAssistantSocket) async throws -> HeatingPlan? {
        do {
            let found: [String: JSONValue] = try await socket.fetch(["type": "automation/config", "entity_id": .string(schedule)])
            guard case .object(let config) = found["config"] else { return nil }
            return PlanAutomation.plan(in: config)
        } catch HomeAssistantError.commandFailed {
            return nil
        }
    }

    private func follow(_ send: @Sendable (House) -> Void) async throws {
        let socket = try await HomeAssistantSocket.open(server)
        self.socket = socket
        let pulse = Task { await socket.keepAlive() }
        defer {
            pulse.cancel()
            socket.close()
            if self.socket === socket { self.socket = nil }
        }
        try await withTaskCancellationHandler {
            let address = Server.webURL(for: socket.url) ?? server.url
            let reading = try await reading(from: socket)
            var states: [String: EntityState] = [:]
            let updates = try await socket.subscribe(
                ["type": "subscribe_entities", "entity_ids": .strings(reading.entityIDs)],
                to: EntityUpdate.self
            )
            var plans: [String: HeatingPlan] = [:]
            var today: DayWeather?
            var isWhite: Bool?
            func house() -> House {
                reading.house(from: states).adding(plans, today, isWhite: isWhite).findingArtwork(at: address)
            }
            for try await update in updates {
                update.apply(to: &states)
                var latest = house()
                heard = latest
                send(latest.asWanted())
                // Plans and the forecast aren't part of any state, so they are read again when theirs changes.
                let schedules = latest.climate.compactMap(\.schedule?.id).filter { update.mentions([$0]) }
                for schedule in schedules { plans[schedule] = try await plan(in: schedule, from: socket) }
                if let weather = blueprint?.weather, update.mentions([weather]) {
                    today = try await socket.today(at: weather)
                    isWhite = try await socket.isWhite(by: weather)
                }
                if house() != latest {
                    latest = house()
                    heard = latest
                    send(latest.asWanted())
                }
            }
        } onCancel: {
            socket.close()
        }
    }

    private func reading(from socket: HomeAssistantSocket) async throws -> any HouseReading {
        if let known { return KnownHouse(house: known) }
        return try await blueprint(from: socket)
    }

    private func blueprint(from socket: HomeAssistantSocket) async throws -> HouseBlueprint {
        async let floors: [Registry.Floor] = socket.fetch(["type": "config/floor_registry/list"])
        async let areas: [Registry.Area] = socket.fetch(["type": "config/area_registry/list"])
        async let devices: [Registry.Device] = socket.fetch(["type": "config/device_registry/list"])
        async let entities: [Registry.Entity] = socket.fetch(["type": "config/entity_registry/list"])
        async let listed: [ListedState] = socket.fetch(["type": "get_states"])
        let states = try await listed.map {
            ($0.entity_id, EntityState(state: $0.state, attributes: $0.attributes))
        }
        let blueprint = HouseBlueprint(
            registry: try await Registry(floors: floors, areas: areas, devices: devices, entities: entities),
            states: Dictionary(states) { first, _ in first }
        )
        self.blueprint = blueprint
        return blueprint
    }
}
