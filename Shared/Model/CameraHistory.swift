import Foundation
import Observation

/// What the cameras recorded. Without a recorder it stays empty, and the app shows only live video.
@MainActor
@Observable
final class CameraHistory {
    private(set) var recordings = Recordings()
    private let service: any HouseService

    init(service: any HouseService) {
        self.service = service
    }

    /// Looks for new events until cancelled. While the recorder doesn't answer, the last ones stay.
    func follow(every interval: Duration = .seconds(30)) async {
        while !Task.isCancelled {
            await load()
            try? await Task.sleep(for: interval)
        }
    }

    func load() async {
        if let latest = try? await service.recordings() { recordings = latest }
    }

    /// Returns once the recorder keeps that much.
    func record(_ camera: Camera.ID, as mode: RecordingMode) async throws {
        try await service.record(camera, as: mode)
        recordings.modes[camera] = mode
        await load()
    }

    func video(from camera: Camera.ID, during time: DateInterval) async throws -> RecordedVideo {
        try await service.recordedVideo(from: camera, during: time)
    }

    func film(from camera: Camera.ID, at date: Date) async throws -> PreviewFilm? {
        try await service.previewFilm(from: camera, at: date)
    }

    /// The last week's sleeps.
    func naps(on camera: Camera.ID) async throws -> NapLog {
        let now = Date.now
        // A minute ahead, because the clocks can differ.
        return try await service.naps(on: camera, during: DateInterval(start: now - 8 * 24 * 3600, end: now + 60))
    }

    /// Sets a nap right, adds one that wasn't found, or removes one that wasn't there.
    func correct(_ nap: Nap?, on camera: Camera.ID, to time: DateInterval?) async throws {
        try await service.correct(nap, on: camera, to: time)
    }

    func clip(from camera: Camera, during time: DateInterval) -> CameraClip {
        CameraClip(camera: camera, time: time, service: service)
    }
}
