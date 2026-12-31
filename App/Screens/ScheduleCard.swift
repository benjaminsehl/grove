import SwiftUI

/// What a heater's plan does next, and its times for the next 24 hours. A tap on a time changes it, and the top opens the whole schedule.
struct ScheduleCard: View {
    let climate: Climate
    let schedule: HeatingSchedule
    let plan: HeatingPlan
    let forecast: HeatingForecast
    @Environment(HouseStore.self) private var store
    @State private var draft = PlanDraft()

    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack(alignment: .leading, spacing: 14) {
                NavigationLink(value: HomePage.schedule(climate.id)) { header(at: context.date) }.buttonStyle(.plain)
                if schedule.isRunning, !isAway { times(at: context.date) }
            }
            .padding(16)
            .cardBackground()
        }
        .modifier(PlanEditing(climate: climate, draft: draft, forecast: forecast))
        .task(id: forecast.readings?.last?.time) {
            guard let warmUp = await forecast.learned(by: climate, from: store) else { return }
            draft.keep(warmUp, for: climate, in: store)
        }
    }

    private func header(at date: Date) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title(at: date)).font(.body.weight(.semibold))
                if let detail = detail(at: date) { Text(detail).font(.footnote).foregroundStyle(.secondary) }
            }
            Spacer()
            Text("Schedule").font(.body.weight(.semibold)).foregroundStyle(.ember)
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.ember).accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .contentShape(.rect)
    }

    private func times(at date: Date) -> some View {
        PlanTimes(plan: shown, weather: weather, now: date) { draft.editing = .upcoming($0) }
            .disabled(draft.saving != nil)
    }

    private func detail(at date: Date) -> String? {
        guard schedule.isRunning, !isAway else { return nil }
        if let start = forecast.outlook(for: shown, of: climate, in: store.house, at: date)?.start {
            return "Heat starts \(start.minuteOfDay.timeOfDay)"
        }
        return shown.dependsOnWeather ? (weather ?? .cold).name : nil
    }

    /// The new plan as soon as it is saved, before Home Assistant has it.
    private var shown: HeatingPlan { draft.saving ?? plan }
    private var weather: DayWeather? { store.house?.outdoors?.day }

    private var isAway: Bool {
        store.house?.isAway(for: plan) == true
    }

    private func title(at date: Date) -> String {
        if !schedule.isRunning { return "Paused" }
        if isAway { return "Turned down while you’re out" }
        return shown.next(after: date, weather: weather) ?? "The same all day"
    }
}
