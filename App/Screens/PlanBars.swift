import SwiftUI

/// A day's plan as blocks, wider for longer and taller for warmer.
struct PlanBars: View {
    let day: HeatingPlan.Day
    let weather: DayWeather?

    private static let height: CGFloat = 92
    private static let gap: CGFloat = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { space in
                ForEach(day.stretches, id: \.minutes) { stretch in
                    bar(stretch.target, width: space.size.width * Double(stretch.minutes.count) / (24 * 60))
                        .offset(x: space.size.width * Double(stretch.minutes.lowerBound) / (24 * 60))
                }
            }
            .frame(height: Self.height)
            HStack {
                ForEach([0, 6, 12, 18], id: \.self) { hour in
                    Text((hour * 60).timeOfDay).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .accessibilityHidden(true)
    }

    private func bar(_ target: HeatingTarget, width: CGFloat) -> some View {
        let warmth = share(of: target) ?? 0
        return RoundedRectangle(cornerRadius: 9)
            .fill(target.shown(on: weather) == nil ? Color.wall.opacity(0.6) : .glow.opacity(0.4 + 0.6 * warmth))
            .overlay(alignment: .top) {
                Text(target.text(on: weather))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(target.shown(on: weather) == nil || warmth <= 0.5 ? Color.primary : .black)
                    .padding(.top, 8)
                    .opacity(width > 40 ? 1 : 0)
            }
            .frame(width: max(6, width - Self.gap), height: Self.height * (0.4 + 0.6 * warmth))
            .frame(height: Self.height, alignment: .bottom)
    }

    /// From 0 for the coldest temperature of the day to 1 for the warmest. Nil is off.
    private func share(of target: HeatingTarget) -> Double? {
        guard let degrees = target.shown(on: weather) else { return nil }
        let all = day.changes.compactMap { $0.target.shown(on: weather) }
        guard let low = all.min(), let high = all.max(), low < high else { return 1 }
        return (degrees - low) / (high - low)
    }
}
