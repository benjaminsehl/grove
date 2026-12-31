import Foundation
import Testing
@testable import Home

/// The automation itself was tried out on a real Home Assistant. These tests guard what the app relies on.
struct PlanAutomationTests {
    private let automation = PlanAutomation(climate: "climate.main", name: "Den", plan: .demoHouse, weather: "weather.home")

    @Test func `a plan comes back out of its automation unchanged`() throws {
        #expect(automation.id == "grove_heating_main")
        #expect(PlanAutomation.plan(in: try automation.config()) == .demoHouse)
        #expect(PlanAutomation.plan(in: ["variables": .object([:])]) == nil)
        #expect(PlanAutomation.plan(in: [:]) == nil)
    }

    @Test func `a plan from before the switches for coming home still opens, with both off`() throws {
        let json = #"{"isOn": true, "target": {"warmTo": 17}, "longTarget": {"warmTo": 15}}"#
        let away = try JSONDecoder().decode(HeatingPlan.Away.self, from: Data(json.utf8))
        #expect(away.isOn && away.target.warmTo == 17 && !away.countsSensors && !away.startsOnTheWay)
    }

    @Test func `it wakes at every time, looks every few minutes whether to start early, and wakes when people come and go`() throws {
        #expect(try times("time") == ["05:00:00", "06:00:00", "09:00:00", "20:00:00", "22:00:00"])
        #expect(try triggers("warm").count == 1)
        #expect(try triggers("left").count == 2)
        #expect(try triggers("back").count == 1)
    }

    @Test func `a time for one date only wakes it too`() throws {
        var plan = HeatingPlan.demoHouse
        plan.oneOffs = [.init(date: "2026-12-30", changes: [.init(minute: 7 * 60, target: .init(warmTo: 20))])]
        let automation = PlanAutomation(climate: "climate.main", name: "Den", plan: plan)
        #expect(try triggers("time", of: automation).flatMap { $0["at"]?.strings ?? [] }.contains("07:00:00"))
        #expect(PlanAutomation.plan(in: try automation.config()) == plan)
    }

    @Test func `a plan from before early starts still opens`() throws {
        let json = #"{"days": [{"week": "all", "changes": [{"minute": 360, "target": {"warmTo": 21}}]}], "startsEarlyInDeepCold": false, "away": {"isOn": false, "target": {}, "longTarget": {}}}"#
        let plan = try JSONDecoder().decode(HeatingPlan.self, from: Data(json.utf8))
        #expect(plan.warmUp == nil && plan.oneOffs.isEmpty && plan.corrections.isEmpty)
    }

    @Test func `it listens to rooms and phones only when the plan asks for it`() throws {
        var plan = HeatingPlan.demoHouse
        func automation() -> PlanAutomation {
            PlanAutomation(climate: "climate.main", name: "Den", plan: plan, people: ["person.a"], sensors: ["binary_sensor.den"])
        }
        #expect(try triggers("seen", of: automation()).isEmpty)
        #expect(try triggers("coming", of: automation()).isEmpty)
        plan.away.countsSensors = true
        plan.away.startsOnTheWay = true
        #expect(try triggers("seen", of: automation()).count == 1)
        #expect(try triggers("left", of: automation()).count == 3)
        #expect(try triggers("coming", of: automation()).first?["entity_id"]?.strings == ["person.a"])
        #expect(PlanAutomation.plan(in: try automation().config()) == plan)
    }

    @Test func `Apple Home says who is out when the house has its switch`() throws {
        var plan = PlanAutomation(climate: "climate.main", name: "Den", plan: .demoHouse, people: ["person.a"])
        #expect(try triggers("back", of: plan).first?["entity_id"]?.string == "zone.home")
        #expect(try triggers("arrived", of: plan).isEmpty)
        plan.hasEveryoneOutSwitch = true
        #expect(try triggers("back", of: plan).first?["entity_id"]?.string == PlanPresence.everyoneOutSwitch)
        #expect(try triggers("arrived", of: plan).count == 1)
    }

    @Test func `Leave Home turns the heating down, if the plan does that at all`() throws {
        var plan = PlanAutomation(climate: "climate.main", name: "Den", plan: .demoHouse)
        #expect(try triggers("leaving", of: plan).isEmpty)
        plan.leaveScript = "script.leave_home"
        #expect(try triggers("leaving", of: plan).first?["event_data"] == .object(["entity_id": "script.leave_home"]))
        let floor = PlanAutomation(climate: "climate.main", name: "Den", plan: .demoBaseboard, leaveScript: "script.leave_home")
        #expect(try triggers("leaving", of: floor).isEmpty)
    }

    @Test func `after Leave Home it waits until the house knows whether anyone is in`() {
        #expect(PlanPresence(hasSwitch: false).stayed.count == 2)
        let steps = PlanPresence(hasSwitch: true).stayed.compactMap { step -> String? in
            guard case .object(let step) = step else { return nil }
            return step["wait_template"]?.string
        }
        #expect(steps == [
            "{{ states('input_boolean.everyone_out') == 'on' or is_state('input_select.who_is_in', 'seen') }}",
            "{{ not is_state('input_select.who_is_in', 'waiting') }}",
        ])
    }

    @Test func `a plan that ignores who is home doesn't listen for it`() throws {
        let plan = PlanAutomation(climate: "climate.main", name: "Den", plan: .demoBaseboard)
        #expect(try triggers("left", of: plan).isEmpty)
        #expect(try triggers("warm", of: plan).isEmpty)
    }

    /// Home Assistant works through the values of one step in an order the app can't choose.
    @Test func `no step uses a value from the same step`() throws {
        guard case .array(let actions) = try automation.config()["actions"] else { throw HomeAssistantError.unexpectedMessage }
        let steps = actions.compactMap { action -> [String: JSONValue]? in
            guard case .object(let step) = action, case .object(let values) = step["variables"] else { return nil }
            return values
        }
        #expect(steps.count > 4)
        for step in steps {
            for template in step.values.compactMap(\.string) where template.contains("{{") {
                // What follows a dot is part of a value, not a value itself.
                let paths = template.split { !$0.isLetter && !$0.isNumber && !"_'.".contains($0) }
                let words = Set(paths.compactMap { $0.split(separator: ".").first.map(String.init) })
                #expect(words.isDisjoint(with: step.keys), "\(template)")
            }
        }
    }

    private func triggers(_ id: String, of automation: PlanAutomation? = nil) throws -> [[String: JSONValue]] {
        guard case .array(let all) = try (automation ?? self.automation).config()["triggers"] else { return [] }
        return all.compactMap { trigger in
            guard case .object(let trigger) = trigger, trigger["id"]?.string == id else { return nil }
            return trigger
        }
    }

    private func times(_ id: String) throws -> [String] {
        try triggers(id).flatMap { $0["at"]?.strings ?? [] }
    }
}
