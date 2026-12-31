import Foundation

/// Where a house comes from: Home Assistant, or the built-in demo.
protocol HouseService: Sendable {
    /// The house now, then again after every change. Ends by throwing when the connection drops.
    func houses() -> AsyncThrowingStream<House, any Error>
    func perform(_ command: HouseCommand) async throws
    /// Ends the houses with a `CancellationError`, so that the next ones have what was added, moved or renamed.
    func hangUp() async
    /// What a heater measured since then, oldest first.
    func temperatures(of id: Climate.ID, since start: Date) async throws -> [TemperatureReading]
    /// How it was outside since then, and will be for a day or two.
    func outside(since start: Date) async throws -> OutsideHours
    func place() async throws -> HousePlace
    /// Replaces a heater's plan. It is followed at once if asked for, unless its schedule is paused.
    func save(_ plan: HeatingPlan, for climate: Climate, isFollowed: Bool) async throws
    /// What a camera sees now, as a picture file.
    func picture(from id: Camera.ID) async throws -> Data
    /// Starts a camera's video, and says where to play it from.
    func video(from id: Camera.ID) async throws -> URL
    /// Asks for a camera's video straight to this device, which starts sooner. The offer is a WebRTC session description.
    /// The video ends when nobody listens to the answers any more.
    func directVideo(from id: Camera.ID, for offer: String) async throws -> AsyncThrowingStream<DirectVideoAnswer, any Error>
    /// What the recorder has kept, or nothing when there is no recorder.
    func recordings() async throws -> Recordings
    /// Chooses how much of a camera is kept.
    func record(_ id: Camera.ID, as mode: RecordingMode) async throws
    /// Where to play recorded video from. The player finds out whether there is any.
    func recordedVideo(from id: Camera.ID, during time: DateInterval) async throws -> RecordedVideo
    /// The small film with this moment in it, or nil when nothing was recorded then.
    func previewFilm(from id: Camera.ID, at date: Date) async throws -> PreviewFilm?
    /// Gets a piece of recorded video, as a file. Throws when nothing was recorded then.
    func recording(from id: Camera.ID, during time: DateInterval) async throws -> URL
    /// The sleeps of the child in a camera's room.
    func naps(on id: Camera.ID, during time: DateInterval) async throws -> NapLog
    /// Sets a nap right, adds one that wasn't found, or removes one that wasn't there.
    func correct(_ nap: Nap?, on id: Camera.ID, to time: DateInterval?) async throws
    /// The cover of a song or playlist, as a picture file.
    func artwork(at url: URL) async throws -> Data
    /// The games installed on a console.
    func games(on id: MediaPlayer.ID) async throws -> [Game]
    func mediaSettings() async throws -> MediaSettings
    func save(_ settings: MediaSettings) async throws
    func canEditMediaSettings() async throws -> Bool
}

extension HouseService {
    // Only the iPhone and iPad app draw the past, change plans, show cameras and have a Media page, so the other ways to reach a
    // house don't have to know about them.
    func hangUp() async {}
    func temperatures(of id: Climate.ID, since start: Date) async throws -> [TemperatureReading] { [] }
    func place() async throws -> HousePlace { throw HomeAssistantError.notConnected }
    func outside(since start: Date) async throws -> OutsideHours { throw HomeAssistantError.notConnected }
    func save(_ plan: HeatingPlan, for climate: Climate, isFollowed: Bool) async throws { throw HomeAssistantError.notConnected }
    func picture(from id: Camera.ID) async throws -> Data { throw HomeAssistantError.notConnected }
    func video(from id: Camera.ID) async throws -> URL { throw HomeAssistantError.notConnected }
    func directVideo(from id: Camera.ID, for offer: String) async throws -> AsyncThrowingStream<DirectVideoAnswer, any Error> {
        throw HomeAssistantError.notConnected
    }
    func recordings() async throws -> Recordings { Recordings() }
    func record(_ id: Camera.ID, as mode: RecordingMode) async throws { throw HomeAssistantError.notConnected }
    func recordedVideo(from id: Camera.ID, during time: DateInterval) async throws -> RecordedVideo { throw HomeAssistantError.notConnected }
    func previewFilm(from id: Camera.ID, at date: Date) async throws -> PreviewFilm? { nil }
    func recording(from id: Camera.ID, during time: DateInterval) async throws -> URL { throw HomeAssistantError.notConnected }
    func naps(on id: Camera.ID, during time: DateInterval) async throws -> NapLog { NapLog() }
    func correct(_ nap: Nap?, on id: Camera.ID, to time: DateInterval?) async throws { throw HomeAssistantError.notConnected }
    func artwork(at url: URL) async throws -> Data { try await URLSession.shared.data(from: url).0 }
    func games(on id: MediaPlayer.ID) async throws -> [Game] { [] }
    func mediaSettings() async throws -> MediaSettings { MediaSettings() }
    func save(_ settings: MediaSettings) async throws {}
    func canEditMediaSettings() async throws -> Bool { false }
}
