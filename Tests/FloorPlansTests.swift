import Foundation
import Testing
@testable import Home

struct FloorPlansTests {
    @Test func `every floor of the demo house finds its own plan`() throws {
        let plans = try #require(FloorPlans.house)
        for (floor, expected) in zip(House.demo.floors, ["Bathroom", "Kitchen", "Theatre", "Backyard"]) {
            let plan = try #require(plans.plan(for: floor))
            #expect(plan.spaces.contains { $0.name == expected })
        }
    }

    @Test(arguments: [
        ("Bedroom", "Primary Bedroom"), ("Sam's Room", "Sam’s Room"), ("Basement Landing", "Landing"),
        ("Bathroom", "Bathroom"), ("Storage", nil),
    ])
    func `a room is found when either name adds words at the front`(room: String, space: String?) {
        let plan = FloorPlan(
            spaces: ["Kids Bathroom", "Bathroom", "Sam’s Room", "Landing", "Primary Bedroom"].map {
                FloorPlan.Space(name: $0, outlines: [])
            },
            walls: [], windows: [], ground: []
        )
        #expect(plan.space(for: Room(id: "r", name: room, lights: [], scenes: []))?.name == space)
    }

    @Test func `a widget shows the chosen floor, or the main one`() throws {
        let plans = try #require(FloorPlans.house)
        #expect(plans.floor("basement", of: .demo)?.id == "basement")
        #expect(plans.floor(nil, of: .demo)?.id == "main")
        #expect(plans.floor("attic", of: .demo)?.id == "main")
    }

    @Test func `a floor with no drawn rooms has no plan`() throws {
        let attic = Floor(id: "attic", name: "Attic", rooms: [Room(id: "nook", name: "Nook", lights: [], scenes: [])])
        #expect(try #require(FloorPlans.house).plan(for: attic) == nil)
    }

    @Test func `all floors are drawn in one frame, and the garden in its own`() throws {
        let plans = try #require(FloorPlans.house), garden = plans.plans.filter { !$0.ground.isEmpty }
        let floors = plans.plans.filter(\.ground.isEmpty), frame = plans.frame(around: try #require(floors.first))
        #expect(floors.count > 1 && garden.count == 1)
        #expect(floors.allSatisfy { plans.frame(around: $0) == frame && frame.contains($0.bounds) })
        #expect(garden.allSatisfy { plans.frame(around: $0) == $0.bounds })
    }
}
