import SwiftUI
import UIKit.UIGestureRecognizerSubclass

/// Whether more than one finger touches the screen. Then they pinch, and neither of them holds a room or drags the house.
@MainActor
final class HouseTouch {
    /// Stays true until the next touch starts, so that the last finger to leave doesn't count as a tap.
    fileprivate(set) var isShared = false
}

extension EnvironmentValues {
    @Entry var houseTouch: HouseTouch?
}

/// Counts the fingers anywhere in the window, and leaves the touches to whatever is under them.
struct FingerCounter: UIViewRepresentable {
    let touch: HouseTouch

    func makeUIView(context: Context) -> WindowView { WindowView(touch: touch) }

    func updateUIView(_ view: WindowView, context: Context) {}

    /// Sits behind the house and listens to its window.
    final class WindowView: UIView {
        private let recognizer: FingerRecognizer

        init(touch: HouseTouch) {
            recognizer = FingerRecognizer(touch: touch)
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Made in code only") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            recognizer.view?.removeGestureRecognizer(recognizer)
            window?.addGestureRecognizer(recognizer)
        }
    }
}

/// Only looks on, and fails once every finger has left.
private final class FingerRecognizer: UIGestureRecognizer {
    private let touch: HouseTouch

    init(touch: HouseTouch) {
        self.touch = touch
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesEnded = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        touch.isShared = fingers(in: event) > 1
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { leave(event) }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { leave(event) }

    private func leave(_ event: UIEvent) {
        if fingers(in: event) == 0 { state = .failed }
    }

    private func fingers(in event: UIEvent) -> Int {
        (event.allTouches ?? []).count { $0.phase != .ended && $0.phase != .cancelled }
    }
}
