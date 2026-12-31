import Foundation
import Testing
@testable import Home

struct LightPresetTests {
    /// The day's sunset in December.
    private let sunset = time("16:46")

    @Test(arguments: [
        ("06:29", TimeOfDay.night), ("06:30", .morning), ("08:00", .day), ("16:15", .day), ("16:16", .evening),
        ("20:30", .late), ("22:30", .night), ("00:10", .night),
    ])
    func `the day has five parts`(clock: String, expected: TimeOfDay) {
        #expect(TimeOfDay(at: time(clock), sunset: sunset) == expected)
    }

    @Test func `evening comes by seven however late the sun sets`() {
        #expect(TimeOfDay(at: time("18:59"), sunset: time("21:03")) == .day)
        #expect(TimeOfDay(at: time("19:00"), sunset: time("21:03")) == .evening)
        #expect(TimeOfDay(at: time("18:00"), sunset: nil) == .evening)
    }

    @Test(arguments: [("17:00", TimeOfDay.evening), ("18:30", .late), ("19:30", .night), ("06:30", .morning)])
    func `children's rooms are ahead`(clock: String, expected: TimeOfDay) {
        #expect(TimeOfDay(at: time(clock), sunset: time("21:03"), forChildren: true) == expected)
    }

    @Test(arguments: [("Sam’s Room", true), ("Sam's Room", true), ("Kids Bathroom", true), ("Bedroom", false), ("Guest Room", false)])
    func `a child's room goes by its name`(name: String, expected: Bool) {
        #expect(Room(id: "r", name: name, lights: [], scenes: []).isForChildren == expected)
    }

    @Test func `at night only the soft lights come on`() {
        let kitchen = room("Kitchen", [light("Island Pendants"), light("Counter Task Light"), light("Counter Sconces")])
        #expect(kitchen.settings(for: kitchen.lights, at: .night) == ["Counter Sconces": LightSetting(level: 0.03)])
        #expect(kitchen.settings(for: kitchen.lights, at: .evening) == [
            "Island Pendants": LightSetting(level: 0.3), "Counter Task Light": LightSetting(level: 0.5),
            "Counter Sconces": LightSetting(level: 0.3),
        ])
    }

    @Test func `a light that is all there is comes on faintly at night`() {
        let kitchen = room("Kitchen", [light("Island Pendants"), light("Counter Sconces")])
        #expect(kitchen.settings(for: [kitchen.lights[0]], at: .night) == ["Island Pendants": LightSetting(level: 0.03)])
    }

    @Test func `lights that can't dim stay off late, unless nothing else is there`() {
        let laundry = room("Laundry", [light("Main Lights"), light("Wall Lights", isDimmable: false)])
        #expect(laundry.settings(for: laundry.lights, at: .late) == ["Main Lights": LightSetting(level: 0.3)])
        #expect(laundry.settings(for: laundry.lights, at: .day)["Wall Lights"] == LightSetting())
        let porch = room("Porch", [light("Sconce", isDimmable: false), light("Lamp", state: .unreachable)])
        #expect(porch.settings(for: porch.lights, at: .night) == ["Sconce": LightSetting()])
    }

    @Test func `a white is chosen only where Home Assistant doesn't do it`() {
        var gym = room("Gym", [light("Downlights", colors: LightColor.allCases)])
        #expect(gym.settings(for: gym.lights, at: .late) == ["Downlights": LightSetting(level: 0.3, color: .candle)])
        gym.hasAutomaticWhite = true
        #expect(gym.settings(for: gym.lights, at: .late) == ["Downlights": LightSetting(level: 0.3)])
    }

    @Test func `a room comes on for the time of day, and any brightness confirms it`() throws {
        let house = House.demo
        let study = try #require(house.room("study"))
        let command = try #require(house.switching(study, on: true, at: time("23:00")))
        #expect(command == .light(["study.lamp": LightSetting(level: 0.03)]))
        #expect(house.setting(command.expectedStates).room("study")?.brightness == 0.03)
        let brighter = house.setting(["study.lamp": .light(.on(brightness: 0.4))])
        #expect(brighter.confirms(.lit(LightSetting(level: 0.03)), for: "study.lamp"))
        #expect(!house.confirms(.lit(LightSetting(level: 0.03)), for: "study.lamp"))
    }

    @Test func `Home Assistant gets one call that says how each light should be`() {
        let command = HouseCommand.light([
            "light.den": LightSetting(level: 0.3, color: .candle), "switch.loft_lights": LightSetting(),
        ])
        #expect(command.serviceCall == [
            "type": "call_service", "domain": "scene", "service": "apply",
            "service_data": .object(["entities": .object([
                "light.den": .object([
                    "state": "on", "brightness": .number(77), "color_mode": "color_temp", "color_temp_kelvin": .number(2200),
                ]),
                "switch.loft_lights": .object(["state": "on"]),
            ])]),
        ])
    }

    @Test func `the house knows its sunset and which rooms change their own white`() {
        var states = Fixtures.states
        states["sun.sun"] = EntityState(
            state: "above_horizon", attributes: ["next_setting": "2026-12-28T21:46:10.500000+00:00"]
        )
        states["switch.adaptive_lighting_studio"] = EntityState(state: "on", attributes: [:])
        let blueprint = HouseBlueprint(registry: Fixtures.registry, states: states)
        #expect(blueprint.entityIDs.contains("sun.sun"))
        let house = blueprint.house(from: states)
        #expect(house.sunset == Date(timeIntervalSince1970: 1_798_494_370.5))
        #expect(house.room("studio")?.hasAutomaticWhite == true)
        #expect(house.room("den")?.hasAutomaticWhite == nil)
    }

    private func room(_ name: String, _ lights: [Light]) -> Room {
        Room(id: name, name: name, lights: lights, scenes: [])
    }

    private func light(
        _ name: String, isDimmable: Bool = true, state: LightState = .off, colors: [LightColor] = []
    ) -> Light {
        Light(id: name, name: name, isDimmable: isDimmable, state: state, colors: colors)
    }
}

private func time(_ clock: String) -> Date {
    let parts = clock.split(separator: ":").compactMap { Int($0) }
    return Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: parts[0], minute: parts[1]))!
}
