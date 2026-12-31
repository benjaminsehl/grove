import Observation

/// A change to a heater's plan, from choosing what to change until Home Assistant has it.
@MainActor @Observable
final class PlanDraft {
    /// The part that is open in the editor.
    var editing: PlanEdit?
    /// The plan on its way to Home Assistant.
    private(set) var saving: HeatingPlan?
    var problem: String?
    @ObservationIgnored private var learning: Task<Void, Never>?

    func save(_ plan: HeatingPlan, for climate: Climate, in store: HouseStore) {
        guard saving == nil, plan != climate.schedule?.plan else { return }
        saving = plan
        Task {
            await learning?.value
            do {
                try await store.save(plan, for: climate)
            } catch {
                problem = error.localizedDescription
            }
            saving = nil
        }
    }

    /// Puts what was learned in the plan without a word, unless someone is busy with it. It is learned again next time
    /// if that fails.
    func keep(_ warmUp: WarmUp, for climate: Climate, in store: HouseStore) {
        // Saving restarts the automation, which would end its asking.
        guard editing == nil, saving == nil, let schedule = climate.schedule, schedule.askingSince == nil,
              var plan = schedule.plan
        else { return }
        plan.warmUp = warmUp
        learning = Task { try? await store.save(plan, for: climate, isFollowed: false) }
    }
}
