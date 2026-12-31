import SwiftUI

/// Tells a tap on a room, two taps and a hold apart. A tap counts at once, so the second of two comes on top of the first.
/// A hold switches real lights, so it only counts for one finger that stays down and in place.
struct RoomPress: ViewModifier {
    let onTap: () -> Void
    var onDoubleTap: () -> Void = {}
    let onHold: () -> Void
    /// True from the moment the finger lands until it lifts, moves away or has held long enough.
    var isPressed: Binding<Bool> = .constant(false)
    @Environment(\.houseTouch) private var touch
    @GestureState private var isDown = false
    /// When the finger came down, by the touch's own clock.
    @State private var start: Date?
    @State private var hasMoved = false
    @State private var hasHeld = false
    @State private var lastTap: Date?
    @State private var holding: Task<Void, Never>?

    /// Short enough to feel like a firm press. A tap takes about 0.1 seconds. How hard a finger presses can't be told: iPhones
    /// no longer measure force, and Apple calls the size of a touch an approximation.
    nonisolated static let hold = 0.3
    /// The most time between two taps.
    nonisolated static let pause = 0.35

    enum Outcome { case tap, hold, neither }

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(press)
            // Also comes when the finger's touch was cancelled.
            .onChange(of: isDown) { if !isDown { letGo() } }
            .onDisappear(perform: letGo)
    }

    private var press: some Gesture {
        // Measured on the screen, because the house itself moves along with a finger that drags it.
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($isDown) { _, isDown, _ in isDown = true }
            .onChanged { value in
                if start == nil { land(at: value.time) }
                if Self.isMove(value.translation) {
                    hasMoved = true
                    stopHolding()
                }
            }
            .onEnded { value in
                let seconds = value.time.timeIntervalSince(start ?? value.time)
                let hasMoved = hasMoved || Self.isMove(value.translation) || touch?.isShared == true
                letGo()
                guard !hasHeld else { return }
                switch Self.outcome(after: seconds, hasMoved: hasMoved) {
                case .tap: tap(at: value.time)
                case .hold: onHold()
                case .neither: break
                }
            }
    }

    private func land(at time: Date) {
        start = time
        hasMoved = false
        hasHeld = false
        isPressed.wrappedValue = true
        holding = Task {
            // In two steps, because while the app is busy the first comes late. The finger may have left by then, and the
            // second gives that time to be noticed.
            try? await Task.sleep(for: .seconds(Self.hold - 0.05))
            try? await Task.sleep(for: .seconds(0.05))
            guard !Task.isCancelled else { return }
            isPressed.wrappedValue = false
            guard touch?.isShared != true else { return }
            hasHeld = true
            onHold()
        }
    }

    private func letGo() {
        start = nil
        stopHolding()
    }

    private func stopHolding() {
        holding?.cancel()
        if isPressed.wrappedValue { isPressed.wrappedValue = false }
    }

    private func tap(at time: Date) {
        if Self.isDouble(time, after: lastTap) {
            lastTap = nil
            onDoubleTap()
        } else {
            lastTap = time
            onTap()
        }
    }

    nonisolated static func outcome(after seconds: TimeInterval, hasMoved: Bool) -> Outcome {
        if hasMoved { return .neither }
        return seconds < hold ? .tap : .hold
    }

    nonisolated static func isMove(_ way: CGSize) -> Bool { hypot(way.width, way.height) > 10 }

    nonisolated static func isDouble(_ time: Date, after last: Date?) -> Bool {
        last.map { time.timeIntervalSince($0) < pause } ?? false
    }
}
