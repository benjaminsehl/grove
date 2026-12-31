import Metal
import UIKit

/// A picture in memory that both iOS and the GPU read. Its dots never change after it was made.
final class FloorImage: @unchecked Sendable {
    let image: UIImage
    let dots: any MTLBuffer
    let width, height, bytesPerRow: Int

    init(image: UIImage, dots: any MTLBuffer, width: Int, height: Int, bytesPerRow: Int) {
        self.image = image
        self.dots = dots
        self.width = width
        self.height = height
        self.bytesPerRow = bytesPerRow
    }
}

/// Makes the picture of a floor for the light of a moment, from its pictures in the light of the sky and of each sun.
/// Unpacks one floor at a time, the most urgent first. A few large ones at once take several times their size in memory.
actor FloorMixer {
    private let queue: (any MTLCommandQueue)?
    private let pipeline: (any MTLComputePipelineState)?

    /// Matches `FloorLight` in FloorMixShader.metal.
    private struct Light {
        var sky, morning, noon, evening: SIMD4<Float>
    }

    private struct Layer {
        let buffer: any MTLBuffer
        let width, height: Int
        let bytesPerRow: Int
        let space: CGColorSpace
    }

    init() {
        let device = MTLCreateSystemDefaultDevice()
        queue = device?.makeCommandQueue()
        pipeline = device?.makeDefaultLibrary()?.makeFunction(name: "mixFloor")
            .flatMap { try? device?.makeComputePipelineState(function: $0) }
    }

    func photo(at url: URL) -> FloorImage? { autoreleasepool { layer(url, keepsColors: true).flatMap(image) } }

    func mix(_ layers: FloorScene.Sunlit, in folder: URL, light: HouseLight.Mix) -> FloorImage? {
        autoreleasepool {
            guard let queue, let pipeline, let sky = layer(folder.appending(path: layers.sky)),
                  let result = queue.device.makeBuffer(length: sky.buffer.length),
                  let commands = queue.makeCommandBuffer(), let encoder = commands.makeComputeCommandEncoder()
            else { return nil }
            var weights = Light(sky: SIMD4(light.sky, 0), morning: .zero, noon: .zero, evening: .zero)
            encoder.setComputePipelineState(pipeline)
            encoder.setBuffer(sky.buffer, offset: 0, index: 1)
            let suns = [
                (layers.morning, light.morning, \Light.morning), (layers.noon, light.noon, \Light.noon),
                (layers.evening, light.evening, \Light.evening),
            ]
            for (index, (file, color, weight)) in suns.enumerated() {
                // A sun too weak to see isn't worth unpacking.
                if let file, color.max() > 0.004, let sun = layer(folder.appending(path: file)),
                   sun.bytesPerRow == sky.bytesPerRow, sun.height == sky.height {
                    weights[keyPath: weight] = SIMD4(color, 0)
                    encoder.setBuffer(sun.buffer, offset: 0, index: index + 2)
                } else {
                    encoder.setBuffer(sky.buffer, offset: 0, index: index + 2)
                }
            }
            encoder.setBytes(&weights, length: MemoryLayout<Light>.stride, index: 0)
            encoder.setBuffer(result, offset: 0, index: 5)
            encoder.dispatchThreads(
                MTLSize(width: sky.bytesPerRow / 4 * sky.height, height: 1, depth: 1),
                threadsPerThreadgroup: MTLSize(width: pipeline.threadExecutionWidth, height: 1, depth: 1)
            )
            encoder.endEncoding()
            commands.commit()
            commands.waitUntilCompleted()
            guard commands.status == .completed else { return nil }
            return image(Layer(buffer: result, width: sky.width, height: sky.height, bytesPerRow: sky.bytesPerRow, space: sky.space))
        }
    }

    /// Unpacks a picture straight into memory that the GPU can read.
    /// - Parameter keepsColors: whether the numbers in it have to stay as they are, or be those of sRGB.
    private func layer(_ url: URL, keepsColors: Bool = false) -> Layer? {
        guard let device = queue?.device, let picture = UIImage(contentsOfFile: url.path)?.cgImage else { return nil }
        // A gray picture, such as a mask, has no space that fits the layout.
        let own = keepsColors && picture.colorSpace?.model == .rgb ? picture.colorSpace : nil
        // What the GPU needs to copy the rows into a texture.
        let alignment = 256, bytesPerRow = (picture.width * 4 + alignment - 1) / alignment * alignment
        guard let space = own ?? CGColorSpace(name: CGColorSpace.sRGB),
              let buffer = device.makeBuffer(length: bytesPerRow * picture.height),
              let context = CGContext(
                  data: buffer.contents(), width: picture.width, height: picture.height, bitsPerComponent: 8,
                  bytesPerRow: bytesPerRow, space: space, bitmapInfo: CGImage.layout
              )
        else { return nil }
        context.draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height))
        return Layer(buffer: buffer, width: picture.width, height: picture.height, bytesPerRow: bytesPerRow, space: space)
    }

    /// The picture uses the buffer's own memory, and lets go of it at the end.
    private func image(_ layer: Layer) -> FloorImage? {
        let bytes = Data(bytesNoCopy: layer.buffer.contents(), count: layer.buffer.length, deallocator: .custom { _, _ in _ = layer })
        guard let provider = CGDataProvider(data: bytes as CFData),
              let image = CGImage(
                  width: layer.width, height: layer.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: layer.bytesPerRow,
                  space: layer.space, bitmapInfo: CGBitmapInfo(rawValue: CGImage.layout), provider: provider, decode: nil,
                  shouldInterpolate: true, intent: .defaultIntent
              )
        else { return nil }
        return FloorImage(
            image: UIImage(cgImage: image), dots: layer.buffer, width: layer.width, height: layer.height, bytesPerRow: layer.bytesPerRow
        )
    }
}

private extension CGImage {
    static let layout = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
}
