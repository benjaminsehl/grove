import SwiftUI

/// The plan for a day as one thin bar with a mark at this minute. The warmest stretch is the brightest.
struct PlanStrip: View {
    let day: HeatingPlan.Day
    let weather: DayWeather?
    let now: Int

    private static let minutes = 24.0 * 60
    private static let gap: CGFloat = 3

    var body: some View {
        GeometryReader { space in
            ForEach(day.stretches, id: \.minutes) { stretch in
                Capsule()
                    .fill(color(of: stretch.target))
                    .frame(width: max(4, width(stretch.minutes.count, in: space) - Self.gap), height: 8)
                    .offset(x: width(stretch.minutes.lowerBound, in: space), y: 4)
            }
            Capsule().fill(.primary).frame(width: 3, height: 16).offset(x: width(now, in: space) - 1.5)
        }
        .frame(height: 16)
        .accessibilityHidden(true)
    }

    private func width(_ minutes: Int, in space: GeometryProxy) -> CGFloat {
        space.size.width * Double(minutes) / Self.minutes
    }

    private func color(of target: HeatingTarget) -> Color {
        guard let degrees = target.shown(on: weather) else { return .wall.opacity(0.6) }
        let all = day.changes.compactMap { $0.target.shown(on: weather) }
        guard let low = all.min(), let high = all.max(), low < high else { return .glow }
        return .glow.opacity(0.35 + 0.65 * (degrees - low) / (high - low))
    }
}
