import MetalKit

/// The house and everything it is drawn with. It takes most of 100 MB, so it is only kept while someone looks at it.
@MainActor
final class HouseModelKit {
    let model: HouseModel
    let queue: any MTLCommandQueue
    let nearest, nearestBehindGlow: any MTLDepthStencilState
    let solid, ground, leaves, glow: any MTLRenderPipelineState

    /// Smooth edges, which every supported device can do.
    nonisolated static let samples = 4
    nonisolated static let format = MTLPixelFormat.bgra8Unorm
    nonisolated static let depthFormat = MTLPixelFormat.depth32Float

    enum SetupError: Error { case noMetal }

    init() async throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(), let library = device.makeDefaultLibrary()
        else { throw SetupError.noMetal }
        self.queue = queue
        nearest = try Self.depth(writes: true, on: device)
        nearestBehindGlow = try Self.depth(writes: false, on: device)
        solid = try await device.makeRenderPipelineState(descriptor: Self.pipeline("Solid", in: library))
        ground = try await device.makeRenderPipelineState(descriptor: Self.pipeline("Ground", in: library))
        leaves = try await device.makeRenderPipelineState(descriptor: Self.pipeline("Leaf", in: library))
        glow = try await device.makeRenderPipelineState(descriptor: Self.pipeline("Glow", in: library, addsLight: true))
        model = try await HouseModel(device: device)
    }

    private static func depth(writes: Bool, on device: any MTLDevice) throws -> any MTLDepthStencilState {
        let descriptor = MTLDepthStencilDescriptor()
        descriptor.depthCompareFunction = .less
        descriptor.isDepthWriteEnabled = writes
        guard let state = device.makeDepthStencilState(descriptor: descriptor) else { throw SetupError.noMetal }
        return state
    }

    private nonisolated static func pipeline(_ name: String, in library: any MTLLibrary, addsLight: Bool = false) -> MTLRenderPipelineDescriptor {
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "house\(name)Vertex")
        descriptor.fragmentFunction = library.makeFunction(name: "house\(name)Fragment")
        descriptor.rasterSampleCount = samples
        descriptor.depthAttachmentPixelFormat = depthFormat
        descriptor.colorAttachments[0].pixelFormat = format
        if addsLight {
            descriptor.inputPrimitiveTopology = .point
            descriptor.colorAttachments[0].isBlendingEnabled = true
            descriptor.colorAttachments[0].destinationRGBBlendFactor = .one
            descriptor.colorAttachments[0].destinationAlphaBlendFactor = .one
        }
        return descriptor
    }
}
