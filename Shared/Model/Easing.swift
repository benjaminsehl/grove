/// How far under the wanted temperature a heater is set. A thermostat heats a little past what it is told, and warm
/// radiators keep going after that, so the house itself ends up about where it should be.
enum Easing {
    /// While it only has to stay warm.
    static let usual = 0.5
    /// While it warms up from far below, because hot radiators then add more.
    static let whenCold = 1.0
    /// This far below what is wanted counts as far.
    static let cold = 1.5
}

extension HeatingPlan.Day {
    /// The coolest time of the day is never eased, so nights don't get colder than the plan says.
    func isEased(_ change: HeatingPlan.Change) -> Bool {
        guard let warmTo = change.target.warmTo else { return false }
        return changes.contains { $0.target.warmTo.map { $0 < warmTo } ?? false }
    }

    /// The time that a heater set to `warmTo` is following: the one that holds, or a warmer one that it started early for.
    func followed(at minute: Int, by warmTo: Double) -> HeatingPlan.Change? {
        guard let now = change(at: minute) else { return nil }
        guard let next = changes.first(where: { $0.minute > minute }), next.minute - minute <= WarmUp.longest,
              let wanted = next.target.warmTo, isWarmer(next), warmTo >= wanted - Easing.cold
        else { return now }
        return next
    }
}
