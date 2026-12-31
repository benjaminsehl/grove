import Foundation
import Observation

/// The newest picture from each camera that someone has looked at. They are only kept in memory, never in a file.
@MainActor
@Observable
final class CameraPictures {
    private(set) var latest: [Camera.ID: CameraPicture] = [:]
    private let service: any HouseService

    init(service: any HouseService) {
        self.service = service
    }

    /// Gets new pictures until cancelled. While the camera doesn't answer, the last one stays, with its time.
    func follow(_ camera: Camera, every interval: Duration) async {
        while !Task.isCancelled {
            if let data = try? await service.picture(from: camera.id) {
                latest[camera.id] = CameraPicture(data: data, time: .now)
            }
            try? await Task.sleep(for: interval)
        }
    }

    /// Where to play one of a camera's `videos` from. It works for one viewing.
    func url(of video: String) async throws -> URL {
        try await service.video(from: video)
    }

    /// Asks for one of a camera's `videos` straight to this device.
    func direct(_ video: String, for offer: String) async throws -> AsyncThrowingStream<DirectVideoAnswer, any Error> {
        try await service.directVideo(from: video, for: offer)
    }
}
