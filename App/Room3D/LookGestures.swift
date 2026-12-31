import MetalKit
import SwiftUI

/// Drag to look around a room, pinch to zoom, and pinch far out to leave. A tap on a lamp switches it, and a drag up or down from a lamp dims it.
/// A tap on a doorway goes through it.
@MainActor
final class LookGestures: NSObject, UIGestureRecognizerDelegate {
    var viewer: RoomPictureRenderer?
    var lamps: LampTouches?
    var onDoorway: (Doorway) -> Void = { _ in }
    var onLeave: () -> Void = {}
    private weak var canvas: MTKView?
    private var recognizers: [UIGestureRecognizer] = []
    private var zoomAtStart: Float = 1
    private var isDimming = false
    private var touchDown = CGPoint.zero

    /// Half as wide as a finger needs, in points.
    private static let finger: Float = 26

    func listen(to canvas: MTKView) {
        self.canvas = canvas
        addGestures(to: canvas)
    }

    /// For a picture that goes away, maybe under the finger.
    func stop() {
        stopDimming()
        for recognizer in recognizers { recognizer.view?.removeGestureRecognizer(recognizer) }
        recognizers = []
    }

    private func addGestures(to view: UIView) {
        let drag = UIPanGestureRecognizer(target: self, action: #selector(drag))
        drag.maximumNumberOfTouches = 1
        drag.delegate = self
        let tap = UITapGestureRecognizer(target: self, action: #selector(tap))
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(zoom))
        for recognizer in [drag, tap, pinch] {
            view.addGestureRecognizer(recognizer)
            recognizers.append(recognizer)
        }
    }

    /// A drag only begins once the finger has moved, and doesn't say from where.
    func gestureRecognizer(_ drag: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        if drag.numberOfTouches == 0 { touchDown = touch.location(in: canvas) }
        return true
    }

    /// A drag that starts on the picture only looks around, also from the edge of the screen. Going back by swipe waits for
    /// it, and so only works on the controls.
    func gestureRecognizer(_ drag: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        other is UIPanGestureRecognizer || other.goesBack(from: canvas)
    }

    @objc private func tap(_ tap: UITapGestureRecognizer) {
        guard let view = canvas, let viewer else { return }
        let size = SIMD2<Float>(view.bounds.size)
        let direction = viewer.camera.direction(through: SIMD2(tap.location(in: view)), in: size)
        let finger = viewer.camera.angle(of: Self.finger, in: size)
        if lamps?.tap(toward: direction, finger: finger) == true { return }
        guard let door = viewer.scene.doorway(toward: direction, finger: finger / 2), RoomPicture.folder(named: door.to) != nil
        else { return }
        if !UIAccessibility.isReduceMotionEnabled { viewer.walk(to: door, in: view) }
        onDoorway(door)
    }

    @objc private func drag(_ drag: UIPanGestureRecognizer) {
        guard let view = canvas, let viewer else { return }
        let moved = drag.translation(in: view)
        if drag.state == .began { isDimming = startDimming(drag, in: view) }
        drag.setTranslation(.zero, in: view)
        if isDimming {
            lamps?.drag(up: -moved.y)
            if drag.state != .began, drag.state != .changed { stopDimming() }
            return
        }
        viewer.stand()
        viewer.camera.look(by: SIMD2(moved), in: SIMD2(view.bounds.size))
        view.setNeedsDisplay()
    }

    /// A drag that sets off sideways looks around, even from a lamp.
    private func startDimming(_ drag: UIPanGestureRecognizer, in view: UIView) -> Bool {
        let now = drag.location(in: view)
        guard let viewer, let lamps, abs(now.y - touchDown.y) > abs(now.x - touchDown.x) else { return false }
        let size = SIMD2<Float>(view.bounds.size)
        return lamps.startDrag(
            toward: viewer.camera.direction(through: SIMD2(touchDown), in: size),
            finger: viewer.camera.angle(of: Self.finger, in: size)
        )
    }

    private func stopDimming() {
        isDimming = false
        lamps?.endDrag()
    }

    @objc private func zoom(_ pinch: UIPinchGestureRecognizer) {
        guard let view = canvas, let viewer else { return }
        viewer.stand()
        if pinch.state == .began { zoomAtStart = viewer.camera.zoom }
        viewer.camera.zoom = min(max(zoomAtStart / Float(pinch.scale), 0.35), 1.25)
        view.setNeedsDisplay()
        if pinch.state == .ended, Self.leaves(from: zoomAtStart, scale: Float(pinch.scale)) { onLeave() }
    }

    /// Whether a pinch goes back to the house. One that starts close to something only zooms out.
    nonisolated static func leaves(from zoom: Float, scale: Float) -> Bool { zoom > 0.95 && scale < 0.6 }
}

extension SIMD2<Float> {
    init(_ point: CGPoint) { self.init(Float(point.x), Float(point.y)) }
    init(_ size: CGSize) { self.init(Float(size.width), Float(size.height)) }
}
