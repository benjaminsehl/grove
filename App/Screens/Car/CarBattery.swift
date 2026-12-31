import SwiftUI

/// How full the battery is. The handle on it is where charging stops.
struct CarBattery: View {
    let car: Car
    let level: Double
    @Binding var draft: Double?
    let onChange: (Double) -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.12)).frame(height: 10)
                Capsule().fill(color).frame(width: max(width * level, 10), height: 10)
                if let limit = car.limit { handle(at: draft ?? limit, from: limit, width: width) }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 44)
    }

    private var color: Color {
        if car.charging == .charging { return .green }
        return level < Car.lowBattery ? .ember : .primary
    }

    private func handle(at shown: Double, from limit: Double, width: CGFloat) -> some View {
        Capsule()
            .fill(.primary)
            .stroke(.backdrop, lineWidth: 3)
            .frame(width: 10, height: draft == nil ? 26 : 34)
            .frame(width: 44, height: 44)
            .contentShape(.rect)
            // Its middle is on the limit, and it stays inside the page when that is 100%.
            .offset(x: min(width * shown, width - 5) - 22)
            .gesture(drag(from: limit, width: width), isEnabled: isEnabled)
            .animation(.snappy, value: draft == nil)
            .sensoryFeedback(.selection, trigger: draft) { $0 != nil && $1 != nil }
            .accessibilityElement()
            .accessibilityLabel("Charge limit")
            .accessibilityValue(car.percent(shown))
            .accessibilityAdjustableAction { direction in
                guard isEnabled else { return }
                let next = Self.nearest(to: limit + (direction == .increment ? 0.05 : -0.05))
                if next != limit { onChange(next) }
            }
    }

    private func drag(from limit: Double, width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { draft = Self.nearest(to: limit + $0.translation.width / max(width, 1)) }
            .onEnded { _ in
                if let draft, draft != limit { onChange(draft) }
                draft = nil
            }
    }

    /// What the car accepts, in steps of 5%.
    private static func nearest(to limit: Double) -> Double {
        min(max((limit * 20).rounded() / 20, Car.limits.lowerBound), Car.limits.upperBound)
    }
}
