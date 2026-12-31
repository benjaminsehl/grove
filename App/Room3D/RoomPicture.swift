import Foundation
import MetalKit

/// A finished picture of a room in every direction from one spot, kept as one layer for each lamp.
@MainActor
final class RoomPicture {
    let scene: Scene
    /// The main light, which is daylight in a room with a window, then each other light on its own.
    let layers: [LightPicture]
    /// What the lamps of the rooms beyond the doorways add, all in one.
    let next: LightPicture?
    /// Where the picture shows the outside, for a room with clear windows.
    let air: (any MTLTexture)?
    private let folder: URL

    nonisolated static let file = "look.json"
    /// One view of the room, for when the rest can't be drawn.
    nonisolated static let still = "still.jpg"

    enum LoadError: Error { case unreadable }

    /// The folder of a room's picture, or nil when it has none yet.
    nonisolated static func folder(for room: Room) -> URL? { folder(named: room.name) }

    /// The same for a room that Home Assistant doesn't know.
    nonisolated static func folder(named room: String) -> URL? {
        guard let folder = Bundle.main.resourceURL?.appending(path: "Rooms/\(room.fileName)"),
              FileManager.default.fileExists(atPath: folder.appending(path: file).path)
        else { return nil }
        return folder
    }

    init(folder: URL, device: any MTLDevice) async throws {
        scene = try JSONDecoder().decode(Scene.self, from: Data(contentsOf: folder.appending(path: Self.file)))
        self.folder = folder
        guard !scene.lights.isEmpty, scene.lights.count <= RoomPictureRenderer.places, scene.doorwaysFit else { throw LoadError.unreadable }
        air = if let air = scene.air {
            try await MTKTextureLoader(device: device).newTexture(URL: folder.appending(path: air.file), options: [.SRGB: false])
        } else { nil }
        (layers, next) = try await Self.pictures(of: scene, in: folder, device: device)
    }

    @concurrent
    private nonisolated static func pictures(
        of scene: Scene, in folder: URL, device: any MTLDevice
    ) async throws -> sending ([LightPicture], LightPicture?) {
        let reader = try LightPictureReader(width: scene.width, device: device)
        var layers: [LightPicture] = []
        for light in scene.lights {
            layers.append(try await reader.picture(at: folder.appending(path: light.file), isMain: layers.isEmpty))
        }
        var next: LightPicture?
        if let file = scene.next { next = try await reader.picture(at: folder.appending(path: file), isMain: false) }
        return (layers, next)
    }

    /// Loads what a moment adds. It isn't kept here, so its memory is free again once the moment is over.
    func picture(of moment: RoomMoment) async throws -> RoomMomentPicture? {
        guard let device = layers.first?.brightness.device else { return nil }
        return try await RoomMomentPicture.load(moment, of: scene, in: folder, device: device)
    }
}

extension RoomPicture {
    /// What `look.json` says about the picture.
    struct Scene: Decodable, Sendable {
        /// How many pixels each layer has all the way around.
        let width: Int
        let lights: [Layer]
        /// How bright the finished picture should be.
        let key: Float
        /// The white balance by day.
        let white: SIMD3<Float>
        /// The main part of the room, where the view settles.
        let yaw, pitch: Float
        /// The yaw that faces the back of the house, so someone keeps facing the same way from room to room.
        let north: Float?
        let doors: [Doorway]?
        /// The file with the light of the rooms beyond the doorways.
        let next: String?
        /// What can go on in the room.
        let moments: [RoomMoment]?
        let air: Air?

        /// The outside, as the picture shows it.
        struct Air: Decodable, Sendable {
            /// White where someone looks outside, and black indoors.
            let file: String
            /// How bright the sky is at noon.
            let sky: Float
        }

        struct Layer: Decodable, Sendable, LampSource {
            let file: String
            /// How much this light brightens the whole picture.
            let mean: Float
            let room: String?
            let words: [String]?
            let name: String?
            /// Where its lamps are: yaw, pitch and how far each reaches around that, all as angles.
            let spots: [SIMD3<Float>]?
        }

        /// A room without a window has a real light in the first place.
        var hasDaylight: Bool { lights.first?.room == nil }

        /// The strength of each layer. Night keeps only a trace of the daylight, because the camera opens up for it.
        func strengths(for levels: [Float]) -> [Float] {
            guard let main = levels.first, let mean = lights.first?.mean else { return [] }
            // Every room keeps the same trace of light, so a dark one doesn't look like a missing picture.
            let trace = 0.0004 / max(mean, 0.01)
            return [max(main, trace)] + levels.dropFirst()
        }

        /// Opens up in the dark as an eye does, though not all the way. A bright room is held back, so white things keep their folds.
        func exposure(for levels: [Float], with moment: Float = 0) -> Float {
            let brightness = brightness(for: levels) + moment
            return key * min(16, pow(brightness, -0.56)) * min(1, pow(0.25 / brightness, 0.35))
        }

        /// Lamps look a little warm, though less than they are, as they do to an eye.
        func whiteBalance(for levels: [Float], with moment: Float = 0) -> SIMD3<Float> {
            let day = (levels.first ?? 0) * (lights.first?.mean ?? 0) / (brightness(for: levels) + moment)
            let byLamp = SIMD3<Float>(0.86, 1, 1.38)
            return byLamp + (white - byLamp) * day.squareRoot()
        }

        /// How bright the whole picture is.
        func brightness(for levels: [Float]) -> Float {
            zip(lights, levels).map { $0.mean * $1 }.reduce(0.0001, +)
        }
    }
}
