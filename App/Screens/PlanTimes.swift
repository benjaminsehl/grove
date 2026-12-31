import SwiftUI

/// The next 24 hours' temperatures side by side, each with its time. The one that counts now stands out, and a tap
/// changes one.
struct PlanTimes: View {
    let plan: HeatingPlan
    let weather: DayWeather?
    let now: Date
    let onChoose: (HeatingPlan.Upcoming) -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            times
            ScrollView(.horizontal) { times }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
        }
    }

    private var times: some View {
        let current = plan.day(on: now, weather: weather)?.change(at: now.minuteOfDay)?.minute
        return HStack(spacing: 8) {
            ForEach(plan.upcoming(after: now, weather: weather), id: \.change.minute) { time in
                let isNow = time.change.minute == current
                Button { onChoose(time) } label: { label(time.change, isNow: isNow) }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isNow ? .isSelected : [])
            }
        }
    }

    private func label(_ change: HeatingPlan.Change, isNow: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(change.minute.timeOfDay).font(.caption).opacity(0.65)
            Text(change.target.text(on: weather)).font(.body.weight(.semibold))
        }
        .lineLimit(1)
        .fixedSize()
        .foregroundStyle(isNow ? .black : .primary)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isNow ? AnyShapeStyle(.glow) : AnyShapeStyle(.primary.opacity(0.07)), in: .rect(cornerRadius: 14))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
