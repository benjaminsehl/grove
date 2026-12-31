import SwiftUI

/// A heated floor or baseboard on the Climate page: how warm it is, what comes next, and its day as a strip.
struct PlannedHeaterRow: View {
    let climate: Climate
    @Environment(HouseStore.self) private var store

    var body: some View {
        TimelineView(.everyMinute) { context in
            let staleness = climate.staleness(at: context.date)
            NavigationLink(value: HomePage.heater(climate.id)) {
                VStack(alignment: .leading, spacing: 10) {
                    let refusal = climate.refusal(at: context.date, weather: weather)
                    facts(staleness ?? refusal ?? doing(at: context.date), isStale: staleness != nil)
                    if let day = plan?.day(on: context.date, weather: weather) {
                        PlanStrip(day: day, weather: weather, now: context.date.minuteOfDay)
                    }
                }
                .padding(.vertical, 14)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .opacity(climate.setting == nil ? 0.5 : 1)
        }
    }

    private func facts(_ detail: String, isStale: Bool) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(climate.name).font(.body.weight(.semibold))
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            Text(climate.setting == nil ? "" : climate.current?.degrees ?? "")
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(isStale ? .secondary : .primary)
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary).accessibilityHidden(true)
        }
    }

    private var weather: DayWeather? { store.house?.outdoors?.day }

    private var plan: HeatingPlan? {
        climate.schedule.flatMap { $0.isRunning ? $0.plan : nil }
    }

    private func doing(at date: Date) -> String {
        let status = switch (climate.setting?.mode, climate.activity) {
        case (nil, _), (.off, _): climate.status
        case (_, .heating): "Heating to \(climate.setting?.warmTo?.degrees ?? "–")"
        default: "Set to \(climate.setting?.warmTo?.degrees ?? "–")"
        }
        guard let setting = climate.setting,
              let next = plan?.next(after: date, weather: weather, isOff: setting.mode == .off)
        else { return status }
        return "\(status), then \(next.prefix(1).lowercased() + next.dropFirst())"
    }
}
