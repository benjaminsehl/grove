import AVFoundation
import Metal

/// Reads the light of each lamp from its file. The file is a film whose frames are the tiles of one picture, because the
/// device has a decoder for films that is fast and keeps 10 bits.
struct LightPictureReader {
    private let device: any MTLDevice
    private let queue: any MTLCommandQueue
    private let pipeline: any MTLComputePipelineState
    private let cache: CVMetalTextureCache
    /// How wide the picture is in the file, and how wide a tile becomes on this device.
    private let width, tile: Int

    /// How wide a tile is in the file.
    private static let fullTile = 1024
    /// Matches `threads_per_threadgroup` for a square that divides every tile.
    private static let group = 8

    /// Matches `PictureTile` in LightPictureShaders.metal.
    private struct Tile {
        var corner: SIMD2<UInt32>
        var side: Float
        /// The distance between two values the picture can hold, or 0 when it is too small to see.
        var step: Float
    }

    init(width: Int, device: any MTLDevice) throws {
        var cache: CVMetalTextureCache?
        CVMetalTextureCacheCreate(nil, nil, device, nil, &cache)
        guard let cache, let queue = device.makeCommandQueue(),
              let function = device.makeDefaultLibrary()?.makeFunction(name: "layPictureTile")
        else { throw RoomPicture.LoadError.unreadable }
        self.device = device
        self.queue = queue
        self.cache = cache
        self.width = width
        pipeline = try device.makeComputePipelineState(function: function)
        // A device with little memory, such as the 2018 iPad Pro, keeps a smaller picture.
        tile = ProcessInfo.processInfo.physicalMemory < 5_000_000_000 ? Self.fullTile * 3 / 4 : Self.fullTile
    }

    /// The light in every direction, which is twice as wide as it is tall, or only a part of it with its own size.
    func picture(at file: URL, isMain: Bool, size: SIMD2<Int>? = nil) async throws -> LightPicture {
        let size = size ?? SIMD2(width, width / 2)
        let across = size.x / Self.fullTile, down = size.y / Self.fullTile
        let picture = try LightPicture(width: across * tile, height: down * tile, isMain: isMain, device: device)
        let film = AVURLAsset(url: file)
        guard let track = try await film.loadTracks(withMediaType: .video).first else { throw RoomPicture.LoadError.unreadable }
        let reader = try AVAssetReader(asset: film)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr10BiPlanarFullRange,
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ])
        output.alwaysCopiesSampleData = false
        reader.add(output)
        guard reader.startReading() else { throw reader.error ?? RoomPicture.LoadError.unreadable }
        var place = 0
        while let sample = output.copyNextSampleBuffer() {
            guard let frame = sample.imageBuffer else { continue }
            try await lay(frame, at: SIMD2(place % across, place / across), in: picture)
            place += 1
        }
        guard place == across * down else { throw reader.error ?? RoomPicture.LoadError.unreadable }
        return picture
    }

    private func lay(_ frame: CVImageBuffer, at place: SIMD2<Int>, in picture: LightPicture) async throws {
        guard let commands = queue.makeCommandBuffer(), let encoder = commands.makeComputeCommandEncoder(),
              let brightness = plane(0, .r16Unorm, of: frame), let color = plane(1, .rg16Unorm, of: frame)
        else { throw RoomPicture.LoadError.unreadable }
        encoder.setComputePipelineState(pipeline)
        for (plane, target) in [(brightness, picture.brightness), (color, picture.color)] {
            let side = tile * target.width / picture.brightness.width, groups = side / Self.group
            var spot = Tile(
                corner: SIMD2(UInt32(place.x * side), UInt32(place.y * side)), side: Float(side),
                step: target.pixelFormat == .r8Unorm || target.pixelFormat == .rg8Unorm ? 1 / 255 : 0
            )
            encoder.setTexture(CVMetalTextureGetTexture(plane), index: 0)
            encoder.setTexture(target, index: 1)
            encoder.setBytes(&spot, length: MemoryLayout<Tile>.stride, index: 0)
            encoder.dispatchThreadgroups(
                MTLSize(width: groups, height: groups, depth: 1),
                threadsPerThreadgroup: MTLSize(width: Self.group, height: Self.group, depth: 1)
            )
        }
        encoder.endEncoding()
        commands.commit()
        await commands.completed()
        // The decoder may use the frame again as soon as nothing holds it.
        withExtendedLifetime((frame, brightness, color)) {}
        if let error = commands.error { throw error }
    }

    private func plane(_ index: Int, _ format: MTLPixelFormat, of frame: CVImageBuffer) -> CVMetalTexture? {
        var plane: CVMetalTexture?
        CVMetalTextureCacheCreateTextureFromImage(
            nil, cache, frame, nil, format, CVPixelBufferGetWidthOfPlane(frame, index), CVPixelBufferGetHeightOfPlane(frame, index),
            index, &plane
        )
        return plane
    }
}
