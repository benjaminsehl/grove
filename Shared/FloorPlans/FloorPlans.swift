import Foundation

/// Every floor of the house, and the yard.
struct FloorPlans: Sendable {
    /// The plans that ship with the app.
    static let house: FloorPlans? = Bundle.main.url(forResource: "floor-plans", withExtension: "json")
        .flatMap { try? Data(contentsOf: $0) }
        .flatMap { try? FloorPlans(json: $0) }

    let plans: [FloorPlan]

    /// The plan that knows the most of this floor's rooms, so the floors can have any name.
    func plan(for floor: Floor) -> FloorPlan? {
        plans
            .map { plan in (plan: plan, known: floor.rooms.count { plan.space(for: $0) != nil }) }
            .filter { $0.known > 0 }
            .max { $0.known < $1.known }?
            .plan
    }

    /// What to show around a plan: the space that all floors take up together, so they have one scale and line up. The
    /// garden is larger, and has its own.
    func frame(around plan: FloorPlan) -> CGRect {
        guard plan.ground.isEmpty else { return plan.bounds }
        return plans.filter(\.ground.isEmpty).reduce(plan.bounds) { $0.union($1.bounds) }
    }

    /// The floors of a house that can be drawn.
    func floors(of house: House) -> [Floor] {
        house.floors.filter { plan(for: $0) != nil }
    }

    /// The chosen floor, or else the main one.
    func floor(_ chosen: Floor.ID?, of house: House) -> Floor? {
        let floors = floors(of: house)
        return floors.first { $0.id == chosen }
            ?? floors.first { $0.name.localizedCaseInsensitiveContains("main") }
            ?? floors.first
    }
}
