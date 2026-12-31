extension House {
    /// Whether a plan is turned down because everyone is out.
    func isAway(for plan: HeatingPlan) -> Bool {
        guard plan.away.isOn, isEveryoneOut == true else { return false }
        return !(plan.away.countsSensors && isSomeoneSeen == true)
    }
}
