import MetalKit
import SwiftUI

/// Draws the house from where `HouseOrbit` sees it, in the light of a time of day.
@MainActor
final class HouseModelRenderer: NSObject, MTKViewDelegate {
    /// Where a car stands: its place, then which way it faces.
    typealias Parking = SIMD3<Float>

    var daylight: Daylight
    var parking: Parking?
    private let kit: HouseModelKit
    private let orbit: HouseOrbit
    private var lastDraw: CFTimeInterval?
    /// The color of the page, which the ground fades into.
    private var back = SIMD4<Float>.zero

    /// Matches `HouseFrame` in HouseModelShaders.metal.
    private struct Frame {
        var view: simd_float4x4
        var eye, sky, sun, lamps, ground, car: SIMD4<Float>
        var lot: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>)
        var back: SIMD4<Float>
        var glow: Float
    }

    /// Matches `HousePiece` in HouseModelShaders.metal.
    private struct Piece {
        var place = matrix_identity_float4x4
        var isSmooth: Float = 0
    }

    /// What a time of day makes of each light: the sky, the sun and the lamps.
    private static let looks: (day: [SIMD3<Float>], dusk: [SIMD3<Float>], night: [SIMD3<Float>]) = (
        [[0.891, 1.121, 1.438], [1.363, 1.268, 1.118], [0.077, 0.048, 0.025]],
        [[0.427, 0.505, 0.85], [0.196, 0.091, 0.048], [1.753, 1.207, 0.811]],
        [[0.091, 0.141, 0.263], [0, 0, 0], [3.13, 2.155, 1.448]]
    )
    /// Which buffers the frame and the piece go in.
    private static let frameIndex = 5, pieceIndex = 6

    init(kit: HouseModelKit, orbit: HouseOrbit, daylight: Daylight, parking: Parking?) {
        self.kit = kit
        self.orbit = orbit
        self.daylight = daylight
        self.parking = parking
    }

    func makeView() -> MTKView {
        let view = MTKView(frame: .zero, device: kit.queue.device)
        view.colorPixelFormat = HouseModelKit.format
        view.depthStencilPixelFormat = HouseModelKit.depthFormat
        view.depthStencilStorageMode = .memoryless
        view.sampleCount = HouseModelKit.samples
        view.preferredFramesPerSecond = 120
        view.isUserInteractionEnabled = false
        view.delegate = self
        view.drawOnlyWhenAsked()
        return view
    }

    func show(_ color: Color.Resolved, behind view: MTKView) {
        back = [color.red, color.green, color.blue, 1]
        view.clearColor = MTLClearColor(color)
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        view.setNeedsDisplay()
    }

    func draw(in view: MTKView) {
        let now = CACurrentMediaTime(), seconds = Float(min(0.05, now - (lastDraw ?? now - 0.016)))
        let isMoving = orbit.step(seconds)
        lastDraw = isMoving ? now : nil
        if isMoving == view.isPaused {
            if isMoving { view.keepDrawing() } else { view.drawOnlyWhenAsked() }
        }
        guard let commands = kit.queue.makeCommandBuffer(), let pass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable, let encoder = commands.makeRenderCommandEncoder(descriptor: pass)
        else { return }
        var frame = frame(for: SIMD2(view.drawableSize))
        encoder.setVertexBytes(&frame, length: MemoryLayout<Frame>.stride, index: Self.frameIndex)
        encoder.setFragmentBytes(&frame, length: MemoryLayout<Frame>.stride, index: Self.frameIndex)
        encoder.setDepthStencilState(kit.nearest)
        drawSolids(with: encoder)
        drawGround(with: encoder)
        drawPlants(with: encoder)
        drawGlow(with: encoder)
        encoder.endEncoding()
        commands.present(drawable)
        commands.commit()
    }

    private func drawSolids(with encoder: any MTLRenderCommandEncoder) {
        encoder.setRenderPipelineState(kit.solid)
        encoder.setFragmentTextures([kit.model[.brick], kit.model[.slate]], range: 2..<4)
        draw("solid", Piece(), color: .solidColor, light: .solidLight, with: encoder)
        guard let parking else { return }
        let s = sin(parking.z), c = cos(parking.z)
        let place = simd_float4x4(columns: ([c, s, 0, 0], [-s, c, 0, 0], [0, 0, 1, 0], [parking.x, parking.y, -0.02, 1]))
        draw("car", Piece(place: place, isSmooth: 1), color: .carColor, light: .carLight, with: encoder)
    }

    private func draw(
        _ name: String, _ piece: Piece, color: HouseModel.Picture, light: HouseModel.Picture, with encoder: any MTLRenderCommandEncoder
    ) {
        var piece = piece
        encoder.setVertexBytes(&piece, length: MemoryLayout<Piece>.stride, index: Self.pieceIndex)
        encoder.setFragmentBytes(&piece, length: MemoryLayout<Piece>.stride, index: Self.pieceIndex)
        encoder.setFragmentTextures([kit.model[color], kit.model[light]], range: 0..<2)
        // The house itself has no normals, and doesn't read them.
        use(["\(name)_v", "\(name)_a", "\(name)_m", "\(name)_k", "car_n"], with: encoder)
        drawTriangles("\(name)_i", with: encoder)
    }

    private func drawGround(with encoder: any MTLRenderCommandEncoder) {
        encoder.setRenderPipelineState(kit.ground)
        encoder.setFragmentTextures([kit.model[.groundColor], kit.model[.groundLight]], range: 0..<2)
        use(["ground_v"], with: encoder)
        drawTriangles("ground_i", with: encoder)
    }

    private func drawPlants(with encoder: any MTLRenderCommandEncoder) {
        encoder.setRenderPipelineState(kit.leaves)
        encoder.setVertexTexture(kit.model[.groundLight], index: 0)
        encoder.setFragmentTextures([kit.model[.leavesColor], kit.model[.leavesShape]], range: 0..<2)
        for plant in kit.model.contents.plants {
            use(["_v", "_n", "_u", "_o", "_p"].map { plant + $0 }, with: encoder)
            // Each one has five numbers.
            drawTriangles("\(plant)_i", times: kit.model.count(of: "\(plant)_p") / 5, with: encoder)
        }
    }

    private func drawGlow(with encoder: any MTLRenderCommandEncoder) {
        guard daylight.day < 0.98 else { return }
        encoder.setRenderPipelineState(kit.glow)
        encoder.setDepthStencilState(kit.nearestBehindGlow)
        encoder.setVertexBuffer(kit.model.lamps, offset: 0, index: 0)
        encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: kit.model.contents.lamps.count)
    }

    private func use(_ parts: [String], with encoder: any MTLRenderCommandEncoder) {
        for (index, part) in parts.enumerated() {
            encoder.setVertexBuffer(kit.model.shapes, offset: kit.model.start(of: part), index: index)
        }
    }

    private func drawTriangles(_ part: String, times: Int = 1, with encoder: any MTLRenderCommandEncoder) {
        encoder.drawIndexedPrimitives(
            type: .triangle, indexCount: kit.model.count(of: part), indexType: .uint32,
            indexBuffer: kit.model.shapes, indexBufferOffset: kit.model.start(of: part), instanceCount: times
        )
    }

    private func frame(for size: SIMD2<Float>) -> Frame {
        func mixed(_ light: Int) -> SIMD3<Float> {
            Self.looks.day[light] * Float(daylight.day) + Self.looks.dusk[light] * Float(daylight.dusk)
                + Self.looks.night[light] * Float(daylight.night)
        }
        return Frame(
            view: orbit.projection(in: size), eye: SIMD4(orbit.eye, 1),
            sky: SIMD4(mixed(0), 0), sun: SIMD4(mixed(1), 0), lamps: SIMD4(mixed(2), Float(daylight.dusk * 0.75 + daylight.night)),
            ground: SIMD4(kit.model.contents.ground, 0), car: parking.map { SIMD4($0, 1) } ?? .zero, lot: HouseOrbit.lot, back: back,
            glow: min(size.x, size.y) * 2.2
        )
    }
}
