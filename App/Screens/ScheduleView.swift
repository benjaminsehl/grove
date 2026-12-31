import SwiftUI

/// A heater's whole plan: its times for each kind of day, and what it does while everyone is out. Every change is
/// saved in Home Assistant right away.
struct ScheduleView: View {
    let id: Climate.ID
    @Environment(HouseStore.self) private var store
    @State private var weather: DayWeather?
    @State private var week: HeatingPlan.Week?
    @State private var draft = PlanDraft()

    var body: some View {
        let climate = store.house?.climate.first { $0.id == id }
        ScrollView {
            if let climate, let schedule = climate.schedule, let plan = draft.saving ?? schedule.plan {
                sections(climate, schedule, plan)
                    .disabled(draft.saving != nil)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            ScheduleMenu(climate: climate, schedule: schedule, plan: plan, draft: draft)
                        }
                    }
            } else {
                ContentUnavailableView("The schedule can’t be read", systemImage: "calendar")
            }
        }
        .background(.backdrop)
        .navigationTitle(climate.map { $0.kind == .thermostat ? "Schedule" : "\($0.name) schedule" } ?? "Schedule")
        .navigationBarTitleDisplayMode(.inline)
        .modifier(PlanEditing(climate: climate, draft: draft))
    }

    @ViewBuilder
    private func sections(_ climate: Climate, _ schedule: HeatingSchedule, _ plan: HeatingPlan) -> some View {
        let week = plan.hasWeekends ? self.week ?? .of(.now) : .all
        let weather = plan.dependsOnWeather ? self.weather ?? store.house?.outdoors?.day ?? .cold : nil
        VStack(alignment: .leading, spacing: 12) {
            if !schedule.isRunning { paused(schedule) }
            pickers(plan, week, weather)
            if let index = plan.index(week: week, weather: weather) {
                dayCard(plan, index, weather)
            }
            if let weather { Text(weather.meaning).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4) }
            away(climate, plan)
        }
    }

    private func paused(_ schedule: HeatingSchedule) -> some View {
        HStack {
            Text("Paused").font(.body.weight(.semibold))
            Spacer()
            Button("Resume") { store.setSchedule(schedule, isRunning: true) }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(.black)
                .tint(.glow)
        }
        .padding(16)
        .cardBackground()
    }

    @ViewBuilder
    private func pickers(_ plan: HeatingPlan, _ week: HeatingPlan.Week, _ weather: DayWeather?) -> some View {
        if let weather {
            Picker("Weather", selection: Binding { weather } set: { self.weather = $0 }) {
                ForEach(DayWeather.allCases, id: \.self) { Text($0.name).tag($0) }
            }
            .pickerStyle(.segmented)
            .controlSize(.large)
        }
        if plan.hasWeekends {
            Picker("Days", selection: Binding { week } set: { self.week = $0 }) {
                ForEach([HeatingPlan.Week.weekdays, .weekends], id: \.self) { Text($0.name).tag($0) }
            }
            .pickerStyle(.segmented)
            .controlSize(.large)
        }
    }

    private func dayCard(_ plan: HeatingPlan, _ index: Int, _ weather: DayWeather?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            PlanBars(day: plan.days[index], weather: weather).padding(.vertical, 16)
            ForEach(plan.days[index].changes, id: \.minute) { change in
                Divider()
                row(change.minute.timeOfDay, change.target) {
                    draft.editing = .change(change, day: index)
                }
            }
            Divider()
            Button { draft.editing = .newChange(day: index) } label: {
                Label("Add a time", systemImage: "plus")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.ember)
                    .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .cardBackground()
    }

    private func away(_ climate: Climate, _ plan: HeatingPlan) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Toggle(isOn: Binding { plan.away.isOn } set: { isOn in
                var changed = plan
                changed.away.isOn = isOn
                draft.save(changed, for: climate, in: store)
            }) {
                Text("Turn down when everyone is out").font(.body.weight(.semibold))
            }
            .frame(minHeight: 60)
            if plan.away.isOn {
                Divider()
                row("Out", plan.away.target) { draft.editing = .away }
                Divider()
                row("Out for a day", plan.away.longTarget) { draft.editing = .longAway }
            }
        }
        .padding(.horizontal, 16)
        .cardBackground()
    }

    private func row(_ title: String, _ target: HeatingTarget, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(.body.weight(.semibold))
                Spacer()
                Text(target.whole).font(.title3.weight(.semibold)).monospacedDigit()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary).accessibilityHidden(true)
            }
            .frame(minHeight: 60)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack { ScheduleView(id: "main.heat") }
        .modifier(DemoPreview())
}
