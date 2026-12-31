import Foundation
import Metal

/// What something going on in a room adds to its picture.
struct RoomMomentPicture {
    let moment: RoomMoment
    /// The light it gives, if any.
    let glow: LightPicture?
    /// The room's layers for the part that looks different.
    let layers: [LightPicture]

    /// How many of those layers the shader has room for.
    static let places = 4

    @concurrent
    static func load(
        _ moment: RoomMoment, of scene: RoomPicture.Scene, in folder: URL, device: any MTLDevice
    ) async throws -> sending RoomMomentPicture {
        let reader = try LightPictureReader(width: scene.width, device: device)
        var glow: LightPicture?
        if let file = moment.glow {
            let width = moment.width ?? scene.width
            glow = try await reader.picture(at: folder.appending(path: file), isMain: false, size: SIMD2(width, width / 2))
        }
        var layers: [LightPicture] = []
        if let box = moment.box, box.count == 4, let files = moment.layers {
            guard files.count == scene.lights.count, files.count <= Self.places else { throw RoomPicture.LoadError.unreadable }
            for file in files {
                layers.append(try await reader.picture(at: folder.appending(path: file), isMain: layers.isEmpty, size: SIMD2(box[2], box[3])))
            }
        }
        return RoomMomentPicture(moment: moment, glow: glow, layers: layers)
    }
}
