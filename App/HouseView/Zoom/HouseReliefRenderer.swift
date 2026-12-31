import MetalKit
import SwiftUI

/// Flies into the house. The picture of a floor is given back its depth, so it can be seen from closer by.
@MainActor
final class HouseReliefRenderer: NSObject, MTKViewDelegate {
    private let flight: HouseFlight
    private let place: CGRect
    private let back: Color.Resolved
    private let picture, depths: any MTLTexture
    private let kit: HouseReliefKit
    private var progress: Float = 0
    private var lastDraw: CFTimeInterval?
    /// How far it may go. The last part waits for the room.
    var limit: Float

    /// Matches `ReliefFrame` in HouseReliefShaders.metal.
    private struct Frame {
        var eye, forward, right, up, lens, from, ahead, across, above, place: SIMD4<Float>
        var depths: SIMD2<Float>
    }

    init(flight: HouseFlight, place: CGRect, picture: CGImage, depths: URL, back: Color.Resolved, limit: Float) async throws {
        kit = try await HouseReliefKit.shared.value
        let loader = MTKTextureLoader(device: kit.queue.device)
        self.picture = try await loader.newTexture(cgImage: picture, options: [.SRGB: false, .generateMipmaps: true])
        self.depths = try await loader.newTexture(URL: depths, options: [.SRGB: false])
        self.flight = flight
        self.place = place
        self.back = back
        self.limit = limit
    }

    func makeView() -> MTKView {
        let view = MTKView(frame: .zero, device: kit.queue.device)
        view.colorPixelFormat = .bgra8Unorm
        view.depthStencilPixelFormat = .depth32Float
        view.clearDepth = 0
        view.clearColor = MTLClearColor(back)
        view.preferredFramesPerSecond = 120
        view.delegate = self
        return view
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let now = CACurrentMediaTime(), seconds = Float(min(0.05, now - (lastDraw ?? now)))
        lastDraw = now
        // Slows down as it gets to its limit, instead of stopping.
        progress += min(seconds / 1.15, (limit - progress) * min(6 * seconds, 1))
        guard let commands = kit.queue.makeCommandBuffer(), let pass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable, let encoder = commands.makeRenderCommandEncoder(descriptor: pass)
        else { return }
        var frame = frame(for: SIMD2(view.bounds.size))
        encoder.setRenderPipelineState(kit.pipeline)
        encoder.setDepthStencilState(kit.nearest)
        encoder.setVertexBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
        encoder.setVertexTexture(depths, index: 0)
        encoder.setFragmentTexture(picture, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: (depths.width - 1) * (depths.height - 1) * 6)
        encoder.endEncoding()
        commands.present(drawable)
        commands.commit()
    }

    private func frame(for size: SIMD2<Float>) -> Frame {
        let view = flight.view(at: progress, in: size), relief = flight.relief
        return Frame(
            eye: SIMD4(view.eye, 0), forward: SIMD4(view.forward, 0), right: SIMD4(view.right, 0), up: SIMD4(view.up, 0),
            lens: SIMD4(view.reach.x, view.reach.y, view.shift.x, view.shift.y), from: SIMD4(relief.eye, 0),
            ahead: SIMD4(relief.forward, relief.focal), across: SIMD4(relief.right, 0), above: SIMD4(relief.up, 0),
            place: SIMD4(Float(place.minX), Float(place.minY), Float(place.width), Float(place.height)),
            depths: [relief.near, relief.far]
        )
    }
}
