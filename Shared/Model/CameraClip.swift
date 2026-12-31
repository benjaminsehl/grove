import Foundation

/// A piece of recorded video. It is only fetched when someone plays or shares it.
struct CameraClip: Sendable {
    let camera: Camera
    let time: DateInterval
    let service: any HouseService

    /// The video as a file on this device.
    func file() async throws -> URL {
        try await service.recording(from: camera.id, during: time)
    }
}
