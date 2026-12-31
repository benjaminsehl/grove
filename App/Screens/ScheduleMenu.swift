import SwiftUI

/// The choices about a schedule that are made once: pausing it, weekends, and whether it starts early, and coming home.
struct ScheduleMenu: View {
    let climate: Climate
    let schedule: HeatingSchedule
    let plan: HeatingPlan
    let draft: PlanDraft
    @Environment(HouseStore.self) private var store

    var body: some View {
        Menu("Options", systemImage: "ellipsis") {
            Toggle("Different on weekends", isOn: Binding { plan.hasWeekends } set: { isOn in
                save { $0.setHasWeekends(isOn) }
            })
            if climate.kind == .thermostat {
                Toggle("Start heating early", isOn: Binding { plan.warmUp != nil } set: { isOn in
                    save { $0.warmUp = isOn ? WarmUp() : nil }
                })
            }
            if plan.away.isOn {
                Section("When everyone is out") {
                    if store.house?.isSomeoneSeen != nil {
                        Toggle("Check room sensors too", isOn: choice(\.away.countsSensors))
                    }
                    Toggle("Warm up on the way home", isOn: choice(\.away.startsOnTheWay))
                }
            }
            if schedule.isRunning {
                Section {
                    Button("Pause schedule", systemImage: "pause") { store.setSchedule(schedule, isRunning: false) }
                }
            }
        }
        .disabled(draft.saving != nil)
    }

    private func choice(_ path: WritableKeyPath<HeatingPlan, Bool>) -> Binding<Bool> {
        Binding { plan[keyPath: path] } set: { isOn in save { $0[keyPath: path] = isOn } }
    }

    private func save(_ change: (inout HeatingPlan) -> Void) {
        var changed = plan
        change(&changed)
        draft.save(changed, for: climate, in: store)
    }
}
