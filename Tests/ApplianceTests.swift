import Foundation
import Testing
@testable import Home

struct ApplianceTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test func `washers, dryers and dishwashers are found by their status sensor, with their finish time`() throws {
        let house = house(states: [
            "sensor.utility_washer_current_status": "rinsing",
            "sensor.utility_washer_remaining_time": "2026-01-31T18:30:00+00:00",
            "sensor.utility_washer_total_time": "2026-01-31T19:00:00+00:00",
            "sensor.utility_laundry_current_status": "power_off",
            "sensor.utility_laundry_remaining_time": "unknown",
            "sensor.dishwasher_operation_state": "run",
            "sensor.dishwasher_program_finish_time": "2026-01-31T18:45:30.250000+00:00",
            "sensor.robot_current_status": "cleaning",
        ])
        let half = try Date("2026-01-31T18:30:00Z", strategy: .iso8601)
        #expect(house.appliances.map(\.kind) == [.dishwasher, .dryer, .washer])
        #expect(house.appliances.map(\.state) == [.busy("Running"), .off, .busy("Rinsing")])
        #expect(house.appliances[1].finish == nil)
        #expect(house.appliances[2].finish == half)
        #expect(abs(try #require(house.appliances[0].finish).timeIntervalSince(half) - 930.25) < 0.01)
    }

    @Test func `missing and unknown values never look like a running wash`() {
        #expect(house(states: ["sensor.washer_current_status": "unknown"]).appliances.map(\.state) == [.unknown])
        #expect(house(states: ["sensor.washer_current_status": "unavailable"]).appliances.map(\.state) == [.unreachable])
    }

    @Test(arguments: [
        ("end", Appliance.State.finished), ("finished", .finished), ("pause", .paused), ("ready", .ready),
        ("initial", .ready), ("delayedstart", .scheduled), ("actionrequired", .needsAttention),
        ("steam_softening", .busy("Steam softening")),
    ])
    func `each brand's words mean the same thing, and new ones are shown as they are`(name: String, state: Appliance.State) {
        #expect(Appliance.State(homeAssistantName: name) == state)
    }

    @Test func `the time left is rounded up, and left out once it has passed`() {
        #expect(washer(.busy("Rinsing"), finish: now + 21.2 * 60).status(at: now) == "Rinsing, 22 minutes left")
        #expect(washer(.busy("Rinsing"), finish: now + 72 * 60).status(at: now) == "Rinsing, 1 hour, 12 minutes left")
        #expect(washer(.busy("Rinsing"), finish: now - 5).status(at: now) == "Rinsing")
        #expect(washer(.busy("Rinsing"), finish: nil).status(at: now) == "Rinsing")
    }

    @Test func `half a row has room for the time left, or else what it is doing`() {
        // "min" or "mins", depending on the system.
        #expect(washer(.busy("Rinsing"), finish: now + 21.2 * 60).briefStatus(at: now).contains(/^22 mins? left$/))
        #expect(washer(.busy("Rinsing"), finish: nil).briefStatus(at: now) == "Rinsing")
        #expect(washer(.finished, finish: now - 60).briefStatus(at: now) == "Finished")
    }

    @Test func `a finished wash says when, if it knows`() {
        #expect(washer(.finished, finish: nil).status(at: now) == "Finished")
        #expect(washer(.finished, finish: now - 60).status(at: now).hasPrefix("Finished at "))
        #expect(washer(.paused, finish: now + 600).status(at: now) == "Paused")
    }

    @Test func `only a finished or stuck appliance needs someone`() {
        #expect(washer(.finished, finish: nil).needsYou)
        #expect(washer(.needsAttention, finish: nil).needsYou)
        #expect(!washer(.busy("Rinsing"), finish: nil).needsYou)
        #expect(!washer(.unreachable, finish: nil).needsYou)
    }

    @Test func `a door needs someone unless it is known to be locked`() {
        let states: [Door.State] = [.locked, .unlocked, .jammed, .unreachable]
        #expect(states.map { Door(id: "door", name: "Door", state: $0).needsYou } == [false, true, true, true])
    }

    private func washer(_ state: Appliance.State, finish: Date?) -> Appliance {
        Appliance(id: "washer", kind: .washer, state: state, finish: finish)
    }

    /// Sensors whose names start alike belong to one device.
    private func house(states: [String: String]) -> House {
        let entities = states.keys.sorted().map { id in
            Registry.Entity(
                entity_id: id, name: nil, original_name: nil,
                device_id: ["utility_washer", "utility_laundry", "dishwasher"].first { id.contains(".\($0)_") },
                area_id: nil, hidden_by: nil, entity_category: nil, platform: nil
            )
        }
        let states = states.mapValues { EntityState(state: $0, attributes: [:]) }
        return HouseBlueprint(registry: Registry(floors: [], areas: [], devices: [], entities: entities), states: states)
            .house(from: states)
    }
}
