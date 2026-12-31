import Metal
import QuartzCore
import UIKit

/// Draws the sheets of a moment. Each picture lands on the same pixels as the one that SwiftUI shows once the house is still.
final class FloorCanvasView: UIView {
    private let kit: FloorStageKit
    private let canvas = CAMetalLayer()
    private var sheets: [FloorSheet] = []
    private var drawn: Drawn?
    private var pace: CADisplayLink?

    private struct Drawn: Equatable {
        let sheets: [FloorSheet]
        /// In pixels of the window.
        let frames: [CGRect], region: CGRect
    }

    /// Matches `SheetMoment` in FloorStageShaders.metal.
    private struct Moment {
        var lens, rise: SIMD4<Float>
        var tilt, size: SIMD2<Float>
        var buries: Float
    }

    init(kit: FloorStageKit) {
        self.kit = kit
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        canvas.device = kit.queue.device
        canvas.pixelFormat = .bgra8Unorm
        canvas.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        canvas.isOpaque = false
        // The canvas appears and leaves at the same moment as what SwiftUI shows.
        canvas.presentsWithTransaction = true
        layer.addSublayer(canvas)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func show(_ sheets: [FloorSheet], isMoving: Bool) {
        self.sheets = sheets
        keepPace(isMoving && window != nil)
        draw()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        draw()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { keepPace(false) } else { draw() }
    }

    /// A screen that can show 120 pictures a second only does so while something asks for it.
    private func keepPace(_ isMoving: Bool) {
        guard isMoving != (pace != nil) else { return }
        pace?.invalidate()
        pace = isMoving ? CADisplayLink(target: self, selector: #selector(tick)) : nil
        pace?.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        pace?.add(to: .main, forMode: .common)
    }

    @objc private func tick() {}

    private func draw() {
        guard let window, !sheets.isEmpty, UIApplication.shared.applicationState != .background else { return }
        let scale = window.traitCollection.displayScale, corner = convert(CGPoint.zero, to: nil)
        let frames = sheets.map { $0.frame.offsetBy(dx: corner.x, dy: corner.y).roundedEdges(at: scale) }
        // Always all of the window. A canvas that changed its size with the floors showed the last picture in the wrong place.
        let region = CGRect(origin: .zero, size: window.bounds.size).roundedEdges(at: scale)
        let next = Drawn(sheets: sheets, frames: frames, region: region)
        guard next != drawn, region.width >= 1, region.height >= 1 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        canvas.contentsScale = scale
        canvas.frame = CGRect(
            x: region.minX / scale - corner.x, y: region.minY / scale - corner.y, width: region.width / scale, height: region.height / scale
        )
        if canvas.drawableSize != region.size { canvas.drawableSize = region.size }
        if render(next) { drawn = next }
        CATransaction.commit()
    }

    private func render(_ next: Drawn) -> Bool {
        guard let drawable = canvas.nextDrawable(), let commands = kit.queue.makeCommandBuffer() else { return false }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .clear
        // Without this it starts out solid black.
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return false }
        for (sheet, frame) in zip(next.sheets, next.frames) {
            guard let pipeline = kit.steps[sheet.step], var now = moment(of: sheet),
                  !sheet.step.followsWalls || sheet.print.heights != nil
            else { continue }
            var place = SheetPlace(frame.share(of: next.region), size: sheet.frame.size)
            encoder.setRenderPipelineState(pipeline)
            encoder.setVertexBytes(&place, length: MemoryLayout<SheetPlace>.stride, index: 0)
            encoder.setFragmentBytes(&now, length: MemoryLayout<Moment>.stride, index: 0)
            let print = sheet.print
            encoder.setFragmentTextures(
                [print.brightness, print.color, print.solidity, print.heights?.tops, print.heights?.reach], range: 0..<5
            )
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        }
        encoder.endEncoding()
        commands.commit()
        commands.waitUntilScheduled()
        drawable.present()
        return true
    }

    private func moment(of sheet: FloorSheet) -> Moment? {
        guard let place = sheet.print.look.scene.place else { return nil }
        let rise = sheet.rise, scale = sheet.frame.width / place.width
        return Moment(
            lens: [Float(-place.minX * scale), Float(-place.minY * scale), Float(scale), Float(rise.focal)],
            rise: [Float(rise.low), Float(rise.high), Float(rise.floor), Float(sheet.share)],
            tilt: [Float(cos(rise.tilt)), Float(sin(rise.tilt))],
            size: [Float(sheet.frame.width), Float(sheet.frame.height)], buries: rise.buries ? 1 : 0
        )
    }
}

private extension CGRect {
    /// In pixels, with each edge on the nearest one, as SwiftUI does it.
    func roundedEdges(at scale: CGFloat) -> CGRect {
        let left = (minX * scale).rounded(), top = (minY * scale).rounded()
        return CGRect(x: left, y: top, width: (maxX * scale).rounded() - left, height: (maxY * scale).rounded() - top)
    }

    /// Where this is in another rectangle, from 0 to 1.
    func share(of whole: CGRect) -> CGRect {
        offsetBy(dx: -whole.minX, dy: -whole.minY).applying(CGAffineTransform(scaleX: 1 / whole.width, y: 1 / whole.height))
    }
}
