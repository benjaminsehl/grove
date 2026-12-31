import Foundation

/// The part of a plan that is being changed.
enum PlanEdit: Identifiable, Hashable {
    /// A time that is there already. `day` is its place in the plan's days.
    case change(HeatingPlan.Change, day: Int)
    /// A time on the date that it comes next, which can also be changed for that date only.
    case upcoming(HeatingPlan.Upcoming)
    case newChange(day: Int)
    case away, longAway

    var id: Self { self }
}
