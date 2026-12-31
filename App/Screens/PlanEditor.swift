import SwiftUI

/// Changes one time and its temperatures. Nothing happens until Save.
struct PlanEditor: View {
    let climate: Climate
    let edit: PlanEdit
    let plan: HeatingPlan
    let forecast: HeatingForecast?
    let onSave: (HeatingPlan) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(HouseStore.self) private var store
    @State private var target: HeatingTarget
    @State private var minute: Int
    /// Whether to change this date only. Doing that often enough changes the plan as well.
    @State private var isOnce = true

    init(
        climate: Climate, edit: PlanEdit, plan: HeatingPlan, forecast: HeatingForecast?,
        onSave: @escaping (HeatingPlan) -> Void
    ) {
        self.climate = climate
        self.edit = edit
        self.plan = plan
        self.forecast = forecast
        self.onSave = onSave
        let now = Date.now.minuteOfDay / 30 * 30
        let start = switch edit {
        case .change(let change, _): change
        case .upcoming(let time): time.change
        case .newChange(let day): HeatingPlan.Change(minute: now, target: plan.days[day].change(at: now)?.target ?? .off)
        case .away: HeatingPlan.Change(minute: 0, target: plan.away.target)
        case .longAway: HeatingPlan.Change(minute: 0, target: plan.away.longTarget)
        }
        _target = State(initialValue: start.target)
        _minute = State(initialValue: start.minute)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    temperatures.padding(.vertical, 16)
                    if hasTime { time }
                    if case .upcoming(let time) = edit { dates(time.date) }
                    if let forecast { TemperatureToday(climate: climate, forecast: forecast, draft: changed).padding(16).cardBackground() }
                    if climate.kind == .floor { power }
                    if canRemove {
                        Button("Remove this time", role: .destructive, action: remove).frame(minHeight: 56)
                    }
                }
                .padding()
            }
            .background(.backdrop)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
        }
        .presentationDetents(forecast == nil ? [.fraction(0.7), .large] : [.large])
    }

    @ViewBuilder
    private var temperatures: some View {
        if let warmTo = target.warmTo {
            let warmest = target.coolTo.map { $0 - ClimateSetting.smallestGap } ?? climate.range.upperBound
            VStack(spacing: 4) {
                TemperatureStepper(
                    name: "Warm to", value: warmTo,
                    range: climate.range.lowerBound...max(warmest, climate.range.lowerBound),
                    step: climate.step, isLarge: true, isInstant: true
                ) { target.warmTo = $0 }
                Text("Warm to").font(.subheadline).foregroundStyle(.secondary)
            }
        } else {
            Text("Off").font(.system(size: 72, weight: .bold))
        }
        if let coolTo = target.coolTo {
            let coolest = target.warmTo.map { $0 + ClimateSetting.smallestGap } ?? climate.range.lowerBound
            HStack {
                Text("Cool to").font(.body.weight(.semibold))
                Spacer()
                TemperatureStepper(
                    name: "Cool to", value: coolTo,
                    range: min(coolest, climate.range.upperBound)...climate.range.upperBound,
                    step: climate.step, isInstant: true
                ) { target.coolTo = $0 }
            }
            .padding(16)
            .cardBackground()
        }
    }

    private var time: some View {
        DatePicker(
            isWarmer ? "Warm by" : "Starts at", selection: Binding { Date(minuteOfDay: minute) } set: { minute = $0.minuteOfDay },
            displayedComponents: .hourAndMinute
        )
        .font(.body.weight(.semibold))
        .padding(16)
        .cardBackground()
    }

    private func dates(_ date: Date) -> some View {
        Picker("Days", selection: $isOnce) {
            Text(Calendar.current.isDateInToday(date) ? "Today" : "Tomorrow").tag(true)
            Text(usualDays(like: date)).tag(false)
        }
        .pickerStyle(.segmented)
        .controlSize(.large)
    }

    private func usualDays(like date: Date) -> String {
        guard let index = plan.index(week: .of(date), weather: weather) else { return HeatingPlan.Week.all.name }
        return plan.days[index].weather?.name ?? plan.days[index].week.name
    }

    /// Whether the heat starts early for this time, so that it is warm by then.
    private var isWarmer: Bool {
        guard plan.warmUp != nil else { return false }
        let day: HeatingPlan.Day? = switch edit {
        case .change(_, let day), .newChange(let day): changed.days[day]
        case .upcoming(let time): changed.day(on: time.date, weather: weather)
        case .away, .longAway: nil
        }
        return day?.isWarmer(change) ?? false
    }

    private var weather: DayWeather? { store.house?.outdoors?.day }
    private var change: HeatingPlan.Change { HeatingPlan.Change(minute: minute, target: target) }

    /// Floors rest most of the day, so off is one of their temperatures.
    private var power: some View {
        Toggle("Heat", isOn: Binding { target.warmTo != nil } set: { target.warmTo = $0 ? usualWarmth : nil })
            .font(.body.weight(.semibold))
            .padding(16)
            .cardBackground()
    }

    private var usualWarmth: Double {
        plan.days.flatMap(\.changes).compactMap(\.target.warmTo).max() ?? climate.setting?.warmTo ?? climate.range.lowerBound
    }

    private var title: String {
        switch edit {
        case .change, .upcoming: "Change a time"
        case .newChange: "New time"
        case .away: "Out"
        case .longAway: "Out for a day"
        }
    }

    private var hasTime: Bool { edit != .away && edit != .longAway }

    private var canRemove: Bool {
        switch edit {
        case .change(_, let day): plan.days[day].changes.count > 1
        case .upcoming(let time): plan.day(on: time.date, weather: weather)?.changes.count ?? 0 > 1
        case .newChange, .away, .longAway: false
        }
    }

    private func save() { finish(with: changed) }

    /// The plan with this change in it.
    private var changed: HeatingPlan {
        var plan = self.plan
        switch edit {
        case .upcoming(let time) where isOnce: plan.set(change, replacing: time.change, only: time.date, weather: weather)
        case .upcoming(let time): plan.set(change, replacing: time.change, from: time.date, weather: weather)
        case .change(let old, let day): plan.days[day].set(change, replacing: old)
        case .newChange(let day): plan.days[day].set(change)
        case .away: plan.away.target = target
        case .longAway: plan.away.longTarget = target
        }
        return plan
    }

    private func remove() {
        var plan = self.plan
        switch edit {
        case .change(let old, let day): plan.days[day].remove(old)
        case .upcoming(let time) where isOnce: plan.remove(time.change, only: time.date, weather: weather)
        case .upcoming(let time): plan.remove(time.change, from: time.date, weather: weather)
        case .newChange, .away, .longAway: return
        }
        finish(with: plan)
    }

    private func finish(with plan: HeatingPlan) {
        onSave(plan)
        dismiss()
    }
}
