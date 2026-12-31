import SwiftUI
import UIKit

/// A drag that sets off up or down, unless told otherwise. It takes the touch away from the button it started on, so that one never runs.
struct UprightDrag: UIGestureRecognizerRepresentable {
    let isEnabled: Bool
    /// Whether it takes a drag that sets off at this speed.
    var takes: (CGPoint) -> Bool = { abs($0.y) > abs($0.x) }
    /// Gets how far up the finger went since the last time, in points.
    let onMove: (CGFloat) -> Void
    /// Gets how fast the finger still went up, in points a second. Nil when something else took the drag over.
    let onEnd: (CGFloat?) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator(takes: takes) }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        pan.isEnabled = isEnabled
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) {
        context.coordinator.takes = takes
        if pan.isEnabled != isEnabled { pan.isEnabled = isEnabled }
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        switch pan.state {
        case .began, .changed:
            onMove(-pan.translation(in: pan.view).y)
            pan.setTranslation(.zero, in: pan.view)
        case .ended: onEnd(-pan.velocity(in: pan.view).y)
        default: onEnd(nil)
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var takes: (CGPoint) -> Bool

        init(takes: @escaping (CGPoint) -> Bool) { self.takes = takes }

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            return takes(pan.velocity(in: pan.view))
        }
    }
}
