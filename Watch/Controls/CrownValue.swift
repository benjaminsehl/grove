import SwiftUI

/// A page with one value, which the Crown turns. `onMove` hears every step, and `onChange` the last one once it rests.
struct CrownValue<Content: View>: View {
    let level: Double
    var range: ClosedRange<Double> = 0...1
    let step: Double
    var onMove: (Double) -> Void = { _ in }
    let onChange: (Double) -> Void
    /// Draws the value that the Crown is at.
    @ViewBuilder let content: (Double) -> Content
    /// Where the Crown is, also between two steps.
    @State private var draft: Double?
    /// The last step that was passed on.
    @State private var moved: Double?

    var body: some View {
        content(moved ?? level)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .focusable()
            .digitalCrownRotation(
                Binding { draft ?? step(at: level) } set: { turn(to: $0) },
                from: range.lowerBound, through: range.upperBound, by: step, sensitivity: .medium
            )
            .task(id: draft) {
                try? await Task.sleep(for: .milliseconds(400))
                if !Task.isCancelled { rest() }
            }
            .onDisappear(perform: rest)
            .accessibilityAdjustableAction { turn(to: (moved ?? level) + ($0 == .increment ? step : -step)) }
    }

    /// The Crown also reports the value it starts at, which isn't a change.
    private func turn(to value: Double) {
        draft = value
        let rounded = step(at: value)
        guard abs(rounded - (moved ?? level)) >= step / 2 else { return }
        moved = rounded
        onMove(rounded)
    }

    /// The Crown has to start on a step too. Between two steps, its first turn jumps far away.
    private func step(at value: Double) -> Double {
        min(max((value / step).rounded() * step, range.lowerBound), range.upperBound)
    }

    private func rest() {
        if let moved { onChange(moved) }
        moved = nil
        draft = nil
    }
}
