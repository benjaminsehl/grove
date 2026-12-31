import AVFoundation
import MetalKit

/// What a screen in a room's picture shows: a painting, the poster of what is on, or else a very old film, over and over.
@MainActor
final class FilmScreen {
    /// The picture now, with smaller copies of itself down to its average color.
    private(set) var picture: (any MTLTexture)?
    private let device: any MTLDevice
    private let cache: CVMetalTextureCache
    private let player = AVPlayer()
    private let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferMetalCompatibilityKey as String: true,
    ])
    private var isRewinding = false

    /// "A Trip to the Moon" by Georges Méliès, from 1902.
    private static let film = Bundle.main.url(forResource: "film", withExtension: "mp4")

    init?(device: any MTLDevice) {
        var cache: CVMetalTextureCache?
        CVMetalTextureCacheCreate(nil, nil, device, nil, &cache)
        guard let cache else { return nil }
        self.device = device
        self.cache = cache
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        player.actionAtItemEnd = .none
    }

    /// Whether it moves or has yet to show its first picture, so that it has to be drawn again and again.
    var isRunning: Bool { player.rate > 0 || (picture == nil && player.currentItem != nil) }

    func play(_ isPlaying: Bool) {
        if player.currentItem == nil, let film = Self.film {
            let item = AVPlayerItem(url: film)
            item.add(output)
            player.replaceCurrentItem(with: item)
        }
        if isPlaying { player.play() } else { player.pause() }
    }

    /// Shows a still picture instead of the film. Returns false when there is none to be had.
    func show(_ still: Data?) async -> Bool {
        guard let still, let picture = try? await MTKTextureLoader(device: device).newTexture(data: still, options: [.SRGB: true, .generateMipmaps: true])
        else { return false }
        player.pause()
        self.picture = picture
        return true
    }

    /// Takes the newest frame of the film, if there is one.
    func advance(with commands: any MTLCommandBuffer) {
        startAgain()
        let time = output.itemTime(forHostTime: CACurrentMediaTime())
        guard player.currentItem != nil, output.hasNewPixelBuffer(forItemTime: time),
              let frame = output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil), let source = texture(of: frame),
              let target = target(like: source), let encoder = commands.makeBlitCommandEncoder()
        else { return }
        let size = MTLSize(width: source.width, height: source.height, depth: 1)
        encoder.copy(
            from: source, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(), sourceSize: size,
            to: target, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin()
        )
        encoder.generateMipmaps(for: target)
        encoder.endEncoding()
        picture = target
        // The decoder may use the frame again as soon as nothing holds it.
        nonisolated(unsafe) let held = frame
        commands.addCompletedHandler { _ in withExtendedLifetime(held) {} }
    }

    /// At the end of the film.
    private func startAgain() {
        guard !isRewinding, let end = player.currentItem?.duration, end.isNumeric, player.currentTime() >= end else { return }
        isRewinding = true
        Task {
            _ = await player.seek(to: .zero)
            isRewinding = false
        }
    }

    private func texture(of frame: CVPixelBuffer) -> (any MTLTexture)? {
        var texture: CVMetalTexture?
        CVMetalTextureCacheCreateTextureFromImage(
            nil, cache, frame, nil, .bgra8Unorm_srgb, CVPixelBufferGetWidth(frame), CVPixelBufferGetHeight(frame), 0, &texture
        )
        return texture.flatMap(CVMetalTextureGetTexture)
    }

    private func target(like source: any MTLTexture) -> (any MTLTexture)? {
        if let picture, picture.width == source.width, picture.height == source.height, picture.pixelFormat == source.pixelFormat { return picture }
        let shape = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: source.pixelFormat, width: source.width, height: source.height, mipmapped: true
        )
        shape.usage = [.shaderRead, .renderTarget]
        shape.storageMode = .private
        return device.makeTexture(descriptor: shape)
    }
}
