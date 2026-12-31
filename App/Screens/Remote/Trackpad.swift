import SwiftUI
import UIKit

/// Swipe to move and tap to select, or tap near an edge to move one step.
struct Trackpad: View {
    let onPress: (RemoteButton) -> Void
    @State private var steps: TouchSteps?
    @State private var finger: CGPoint?
    @State private var size = CGSize.zero
    @State private var presses: [RemoteButton: Int] = [:]

    var body: some View {
        RoundedRectangle(cornerRadius: 32)
            .fill(.card)
            .overlay { finger.map { Circle().fill(.primary.opacity(0.14)).frame(width: 86).position($0) } }
            .overlay(alignment: .top) { arrow("chevron.up", .up) }
            .overlay(alignment: .bottom) { arrow("chevron.down", .down) }
            .overlay(alignment: .leading) { arrow("chevron.left", .left) }
            .overlay(alignment: .trailing) { arrow("chevron.right", .right) }
            .clipShape(.rect(cornerRadius: 32))
            .contentShape(.rect(cornerRadius: 32))
            .frame(minHeight: 170, maxHeight: 480)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .gesture(TrackpadTouch(onMove: move, onEnd: end))
            .sensoryFeedback(.impact, trigger: presses)
            .accessibilityRepresentation { buttons }
    }

    private func arrow(_ symbol: String, _ button: RemoteButton) -> some View {
        Image(systemName: symbol)
            .font(.title3.weight(.semibold))
            .foregroundStyle(.secondary)
            .symbolEffect(.bounce, value: presses[button])
            .padding(18)
    }

    /// For VoiceOver, which can't feel its way over a trackpad.
    private var buttons: some View {
        VStack {
            Button("Up") { press(.up) }
            Button("Left") { press(.left) }
            Button("Select") { press(.select) }
            Button("Right") { press(.right) }
            Button("Down") { press(.down) }
        }
    }

    private func move(to point: CGPoint) {
        finger = point
        var steps = steps ?? TouchSteps(at: point)
        let button = steps.move(to: point)
        self.steps = steps
        if let button { press(button) }
    }

    /// - Parameter point: Nil when something else took the touch over.
    private func end(at point: CGPoint?) {
        if let point, let button = steps?.end(at: point, in: size) { press(button) }
        steps = nil
        finger = nil
    }

    private func press(_ button: RemoteButton) {
        presses[button, default: 0] += 1
        onPress(button)
    }
}

/// Every touch from the first moment on. A sheet or page underneath doesn't get to move with it.
private struct TrackpadTouch: UIGestureRecognizerRepresentable {
    let onMove: (CGPoint) -> Void
    let onEnd: (CGPoint?) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let touch = UILongPressGestureRecognizer()
        touch.minimumPressDuration = 0
        touch.delegate = context.coordinator
        return touch
    }

    func handleUIGestureRecognizerAction(_ touch: UILongPressGestureRecognizer, context: Context) {
        let point = context.converter.localLocation
        switch touch.state {
        case .began, .changed: onMove(point)
        case .ended: onEnd(point)
        default: onEnd(nil)
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool { other is UIPanGestureRecognizer }
    }
}

#Preview {
    Trackpad { _ in }.padding()
}
