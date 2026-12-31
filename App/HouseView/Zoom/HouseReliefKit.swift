import Metal

/// What every zoom draws with. Making it takes a moment, so it is made once, before the first zoom.
@MainActor
final class HouseReliefKit {
    static let shared = Task { try await HouseReliefKit() }

    let queue: any MTLCommandQueue
    let pipeline: any MTLRenderPipelineState
    let nearest: any MTLDepthStencilState

    enum SetupError: Error { case noMetal }

    private init() async throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary()
        else { throw SetupError.noMetal }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "reliefVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "reliefFragment")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        descriptor.depthAttachmentPixelFormat = .depth32Float
        let depth = MTLDepthStencilDescriptor()
        depth.depthCompareFunction = .greater
        depth.isDepthWriteEnabled = true
        guard let nearest = device.makeDepthStencilState(descriptor: depth) else { throw SetupError.noMetal }
        pipeline = try await device.makeRenderPipelineState(descriptor: descriptor)
        self.queue = queue
        self.nearest = nearest
    }
}
