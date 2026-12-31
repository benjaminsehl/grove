import SwiftUI
import UIKit

/// A drag that sets off sideways. One that goes up or down is left for the page to scroll.
struct SidewaysDrag: UIGestureRecognizerRepresentable {
    /// Gets how far the finger went since the last time, in points.
    let onMove: (CGFloat) -> Void
    /// Whether the finger lifted, or something else took the drag over.
    let onEnd: (_ isDone: Bool) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        switch pan.state {
        case .began, .changed:
            onMove(pan.translation(in: pan.view).x)
            pan.setTranslation(.zero, in: pan.view)
        case .ended: onEnd(true)
        default: onEnd(false)
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let speed = pan.velocity(in: pan.view)
            return abs(speed.x) > abs(speed.y)
        }

        /// Dimming a light never goes back a page.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other.goesBack(from: recognizer.view)
        }
    }
}
