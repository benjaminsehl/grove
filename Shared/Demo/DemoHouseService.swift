import Foundation

/// A pretend house that answers like a real one, for the demo, previews and tests.
actor DemoHouseService: HouseService {
    private var house: House
    private var settings = MediaSettings.demo
    private var recordings = Recordings.demo(at: .now)
    private var naps = Nap.demo(at: .now)
    private var listeners: [AsyncThrowingStream<House, any Error>.Continuation] = []

    init(house: House = .demo) {
        self.house = house
        // Shows made-up naps in a camera's room: launch with `-demoNaps backyard.camera`.
        if let camera = UserDefaults.standard.string(forKey: "demoNaps") { recordings.sleepers = [camera] }
    }

    nonisolated func houses() -> AsyncThrowingStream<House, any Error> {
        AsyncThrowingStream { continuation in
            Task { await listen(continuation) }
        }
    }

    func perform(_ command: HouseCommand) async throws {
        try await Task.sleep(for: .milliseconds(120))
        house = house.setting(states(after: command))
        if case .play(let music, let id) = command { start(music, on: id) }
        if case .run(let scene) = command { startMusic(for: scene) }
        if case .setProjector(_, isOn: true) = command { warmUp() }
        if case .open(let app, let id) = command { house = house.setting([id: .media(.source(app))]) }
        if case .togglePlaying(let id) = command { togglePlaying(id) }
        if case .stepVolume(let id, let isLouder) = command { stepVolume(of: id, isLouder: isLouder) }
        if case .launch(let game, let id) = command { start(game, on: id) }
        if case .seek(let id, let second) = command { seek(to: second, on: id) }
        recordTimes(of: command)
        if case .setSchedule(let id, isRunning: true) = command { followPlan { $0.schedule?.id == id } }
        for listener in listeners {
            listener.yield(house)
        }
    }

    private func startMusic(for scene: HouseScene.ID) {
        guard let favorite = settings.favorites.first(where: { $0.name == House.demoSceneMusic[scene] }) else { return }
        for (id, volume) in favorite.volumes {
            house = house.setting([id: .media(.volume(volume))])
            start(favorite.music, on: id)
        }
    }

    /// Quicker than a real lamp, which takes up to half a minute.
    private func warmUp() {
        house.projector?.change = .warming
        Task {
            try? await Task.sleep(for: .seconds(3))
            house.projector?.change = nil
            for listener in listeners { listener.yield(house) }
        }
    }

    /// Shows the new playlist as if its first song had started.
    private func start(_ music: Music, on id: MediaPlayer.ID) {
        guard let player = house.players.first(where: { $0.id == id }) else { return }
        for index in house.players.indices where house.group(of: player).contains(where: { $0.id == house.players[index].id }) {
            house.players[index].state = .playing
            house.players[index].playlist = music.title
            house.players[index].title = "First Song"
            house.players[index].artist = music.title
            house.players[index].artwork = music.artwork
            house.players[index].content = music.uri
        }
    }

    private func start(_ game: Game, on id: MediaPlayer.ID) {
        guard let index = house.players.firstIndex(where: { $0.id == id }) else { return }
        house.players[index].state = .playing
        house.players[index].title = game.name
        house.players[index].content = game.id
        house.players[index].artwork = game.cover
    }

    private func togglePlaying(_ id: MediaPlayer.ID) {
        guard let player = house.players.first(where: { $0.id == id }) else { return }
        house = house.setting([id: .media(.playing(player.state != .playing))])
    }

    private func stepVolume(of id: MediaPlayer.ID, isLouder: Bool) {
        guard let volume = house.players.first(where: { $0.id == id })?.volume else { return }
        house = house.setting([id: .media(.volume(min(max(volume + (isLouder ? 0.05 : -0.05), 0), 1)))])
    }

    private func seek(to second: Double, on id: MediaPlayer.ID) {
        guard let index = house.players.firstIndex(where: { $0.id == id }),
              let duration = house.players[index].progress?.duration else { return }
        house.players[index].progress = SongProgress(duration: duration, position: second, reported: .now)
    }

    private func recordTimes(of command: HouseCommand) {
        // A door that just moved has lost its old time.
        for index in house.doors.indices where house.doors[index].since == nil {
            house.doors[index].since = .now
        }
        guard case .run(let id) = command else { return }
        func recorded(_ scene: HouseScene) -> HouseScene {
            scene.id == id ? HouseScene(id: id, name: scene.name, lastRun: .now, isRunning: scene.use == .movie) : scene
        }
        changeScenes(recorded)
        if house.scene(id)?.isRunning == true { Task { await finishStarting(id) } }
    }

    /// The film's projector takes a while, as a real one does.
    private func finishStarting(_ id: HouseScene.ID) async {
        try? await Task.sleep(for: .seconds(6))
        changeScenes { scene in
            var scene = scene
            if scene.id == id { scene.isRunning = false }
            return scene
        }
        for listener in listeners { listener.yield(house) }
    }

    private func changeScenes(_ change: (HouseScene) -> HouseScene) {
        house.scenes = house.scenes.map(change)
        for floor in house.floors.indices {
            for room in house.floors[floor].rooms.indices {
                house.floors[floor].rooms[room].scenes = house.floors[floor].rooms[room].scenes.map(change)
            }
        }
    }

    func temperatures(of id: Climate.ID, since start: Date) async throws -> [TemperatureReading] {
        house.heaters.first { $0.id == id }?.demoTemperatures(from: start, to: .now) ?? []
    }

    /// A grey winter day, coldest before sunrise.
    func outside(since start: Date) async throws -> OutsideHours {
        let hours = stride(from: start, to: .now + 48 * 3600, by: 3600).map { time in
            let turn = Double(time.minuteOfDay - 15 * 60) / (24 * 60) * 2 * .pi
            return OutsideHours.Hour(time: time, degrees: 1 + 3 * cos(turn), clouds: 0.8)
        }
        return OutsideHours(hours, latitude: 52, longitude: 0)
    }

    func save(_ plan: HeatingPlan, for climate: Climate, isFollowed: Bool) async throws {
        try await Task.sleep(for: .milliseconds(300))
        guard let index = house.climate.firstIndex(where: { $0.id == climate.id }) else { return }
        house.climate[index].schedule?.plan = plan
        if isFollowed { followPlan { $0.id == climate.id } }
        for listener in listeners { listener.yield(house) }
    }

    /// A plan sets its temperature as soon as it is switched on or changed, as in Home Assistant.
    private func followPlan(where matches: (Climate) -> Bool) {
        guard let index = house.climate.firstIndex(where: matches) else { return }
        house.climate[index].followPlan(at: .now, weather: house.outdoors?.day)
    }

    func picture(from id: Camera.ID) async throws -> Data {
        try Data(contentsOf: recording(of: id, as: "jpg"))
    }

    func video(from id: Camera.ID) async throws -> URL {
        try await Task.sleep(for: .seconds(1))
        return try recording(of: id, as: "mp4")
    }

    func recordings() async throws -> Recordings { recordings }

    func record(_ id: Camera.ID, as mode: RecordingMode) async throws {
        try await Task.sleep(for: .milliseconds(300))
        recordings.modes[id] = mode
        recordings.ends[id] = mode == .live ? .now : nil
    }

    func naps(on id: Camera.ID, during time: DateInterval) async throws -> NapLog {
        // Away for two hours on the second day.
        let gap = Calendar.current.startOfDay(for: .now) - 15 * 3600
        return NapLog(naps: naps, recorded: [
            DateInterval(start: time.start, end: gap), DateInterval(start: gap + 7200, end: time.end),
        ])
    }

    func correct(_ nap: Nap?, on id: Camera.ID, to time: DateInterval?) async throws {
        naps.removeAll { $0 == nap }
        if let time { naps.append(Nap(asleep: time.start, woke: time.end, slept: time.duration)) }
        naps.sort { $0.asleep < $1.asleep }
    }

    /// The demo's videos are a minute long, and start again with every minute of the clock.
    private static let length: TimeInterval = 60

    private func minute(of date: Date) -> DateInterval {
        let seconds = (date.timeIntervalSince1970 / Self.length).rounded(.down) * Self.length
        return DateInterval(start: Date(timeIntervalSince1970: seconds), duration: Self.length)
    }

    func recordedVideo(from id: Camera.ID, during time: DateInterval) async throws -> RecordedVideo {
        RecordedVideo(url: try recording(of: id, as: "mp4"))
    }

    func previewFilm(from id: Camera.ID, at date: Date) async throws -> PreviewFilm? {
        PreviewFilm(time: minute(of: date), file: try recording(of: id, as: "mp4"))
    }

    /// Every moment looks the same in the demo.
    func recording(from id: Camera.ID, during time: DateInterval) async throws -> URL {
        try await Task.sleep(for: .milliseconds(300))
        return try recording(of: id, as: "mp4")
    }

    /// The app has made-up ones, drawn from the 3D rooms.
    private func recording(of id: Camera.ID, as type: String) throws -> URL {
        guard let url = Bundle.main.url(forResource: "demo-\(id)", withExtension: type) else {
            throw HomeAssistantError.notConnected
        }
        return url
    }

    func games(on id: MediaPlayer.ID) async throws -> [Game] {
        ["Night Ridge", "Rally Days", "Emerald", "Tiny Farm"].map { Game(id: $0, name: $0) }
    }

    func mediaSettings() async throws -> MediaSettings { settings }

    func save(_ settings: MediaSettings) async throws { self.settings = settings }

    func canEditMediaSettings() async throws -> Bool { true }

    private func listen(_ continuation: AsyncThrowingStream<House, any Error>.Continuation) {
        listeners.append(continuation)
        continuation.yield(house)
    }

    private func states(after command: HouseCommand) -> [String: DeviceState] {
        switch command {
        case .run(let scene):
            House.demoSceneEffects[scene] ?? [:]
        case .turnOn(let ids):
            Dictionary(uniqueKeysWithValues: house.lights.filter { ids.contains($0.id) }.map {
                ($0.id, .light(.on(brightness: $0.isDimmable ? 0.8 : nil)))
            })
        case .setMedia(let id, .leader):
            // Like Sonos, the next speaker leads when the leader leaves or joins another group.
            handOver(from: id).merging(command.expectedStates) { $1 }
        case .turnOff, .light, .dim, .setColor, .setMode, .setTemperature, .setSchedule, .setMedia, .start, .leaveArt, .showArt, .next, .previous, .seek, .play,
             .open, .openApp, .launch, .press, .togglePlaying, .stepVolume, .stopScript, .setProjector, .setFan, .setCar, .readCar, .lock, .unlock, .arm, .disarm, .setAlarmLights, .shuffle,
             .rememberLights, .restoreLights, .forgetLights:
            command.expectedStates
        }
    }

    private func handOver(from leader: MediaPlayer.ID) -> [String: DeviceState] {
        let others = house.players.filter { $0.leader == leader && $0.id != leader }
        guard let next = others.first else { return [:] }
        return Dictionary(uniqueKeysWithValues: others.map { ($0.id, .media(.leader(next.id))) })
    }
}
