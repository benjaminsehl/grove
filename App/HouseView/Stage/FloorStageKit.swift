import Metal

/// What the change of floors is drawn with. Making it takes a moment, so it is made once, before the first change.
final class FloorStageKit: @unchecked Sendable {
    static let shared = Task(priority: .utility) { try await FloorStageKit() }

    let queue: any MTLCommandQueue
    /// How each picture changes along the way.
    let steps: [FloorSheet.Step: any MTLRenderPipelineState]
    /// Lay a part over a print, add its light, darken all of it, and cut it out along a picture's edges.
    let covers, adds, darkens, cuts: any MTLRenderPipelineState
    /// Take a finished picture apart, into what each texture of a print keeps.
    let brightness, color, solidity, tops, reach: any MTLRenderPipelineState

    enum SetupError: Error { case noMetal }

    private init() async throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(), let library = device.makeDefaultLibrary()
        else { throw SetupError.noMetal }
        func pipeline(
            _ fragment: String, from source: MTLBlendFactor = .one, onto destination: MTLBlendFactor = .oneMinusSourceAlpha
        ) async throws -> any MTLRenderPipelineState {
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: "sheetVertex")
            descriptor.fragmentFunction = library.makeFunction(name: fragment)
            let target = descriptor.colorAttachments[0]
            target?.pixelFormat = .bgra8Unorm
            target?.isBlendingEnabled = true
            target?.sourceRGBBlendFactor = source
            target?.sourceAlphaBlendFactor = source
            target?.destinationRGBBlendFactor = destination
            target?.destinationAlphaBlendFactor = destination
            return try await device.makeRenderPipelineState(descriptor: descriptor)
        }
        func part(_ fragment: String, _ format: MTLPixelFormat) async throws -> any MTLRenderPipelineState {
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: "sheetVertex")
            descriptor.fragmentFunction = library.makeFunction(name: fragment)
            descriptor.colorAttachments[0].pixelFormat = format
            return try await device.makeRenderPipelineState(descriptor: descriptor)
        }
        self.queue = queue
        brightness = try await part("brightnessFragment", .r8Unorm)
        color = try await part("colorFragment", .rg8Unorm)
        solidity = try await part("solidityFragment", .r8Unorm)
        tops = try await part("topsFragment", .rg8Unorm)
        reach = try await part("reachFragment", .r8Unorm)
        covers = try await pipeline("stampFragment")
        adds = try await pipeline("stampFragment", onto: .one)
        cuts = try await pipeline("stampFragment", from: .zero, onto: .sourceAlpha)
        darkens = try await pipeline("shadeFragment")
        steps = [
            .reachesUp: try await pipeline("wallsReachUpFragment"), .givesWay: try await pipeline("groundGivesWayFragment"),
            .arrives: try await pipeline("floorArrivesFragment"), .rises: try await pipeline("wallsRiseFragment"),
        ]
    }
}

/// Where a picture goes. Matches `SheetPlace` in FloorStageShaders.metal.
struct SheetPlace {
    /// From 0 to 1 across the canvas.
    let frame: SIMD4<Float>
    var size = SIMD2<Float>(1, 1)

    init(_ frame: CGRect, size: CGSize? = nil) {
        self.frame = [Float(frame.minX), Float(frame.minY), Float(frame.width), Float(frame.height)]
        if let size { self.size = SIMD2(Float(size.width), Float(size.height)) }
    }
}
