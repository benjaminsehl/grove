import SwiftUI
import UIKit.UIGestureRecognizerSubclass

/// Tells when a finger lands anywhere in the window, sheets included, and leaves the touch to whatever is under it.
struct TouchWatcher: UIViewRepresentable {
    let onTouch: () -> Void

    func makeUIView(context: Context) -> WindowView {
        WindowView(onTouch: onTouch)
    }

    func updateUIView(_ view: WindowView, context: Context) {}

    /// Sits behind the app and listens to its window.
    final class WindowView: UIView {
        private let recognizer: TouchRecognizer

        init(onTouch: @escaping () -> Void) {
            recognizer = TouchRecognizer(onTouch: onTouch)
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

/// Fails as soon as it has seen a touch, so it never takes one.
private final class TouchRecognizer: UIGestureRecognizer {
    private let onTouch: () -> Void

    init(onTouch: @escaping () -> Void) {
        self.onTouch = onTouch
        super.init(target: nil, action: nil)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        onTouch()
        state = .failed
    }
}
