import Foundation
import Testing
@testable import Home

struct EasingTests {
    private let plan = HeatingPlan(
        days: [.init(changes: [
            .init(minute: 360, target: .init(warmTo: 21, coolTo: 26)), .init(minute: 1230, target: .init(warmTo: 18, coolTo: 27)),
        ])],
        away: .init(isOn: true, target: .init(warmTo: 18, coolTo: 27), longTarget: .init(warmTo: 16, coolTo: 29)), warmUp: WarmUp()
    )

    @Test(arguments: [
        // Kept warm, warming up on time, and warming up early.
        (12, 20.5, false, 21.0), (6, 20, true, 21), (5, 20, true, 21), (5, 20.5, false, 21),
        // The night is told as it is.
        (23, 18, false, 18), (3, 18, false, 18),
        // Set by hand.
        (12, 20, false, 20.5), (12, 21, false, 21.5),
    ])
    func `it shows what is wanted, not what the thermostat was told`(hour: Int, told: Double, isBusy: Bool, wanted: Double) {
        let climate = climate(told, isBusy: isBusy)
        #expect(climate.asWanted(at: at(hour), in: house()).setting?.warmTo == wanted)
    }

    @Test(arguments: [(12, 20.5, false), (6, 20, true), (5, 20, true), (3, 18, false)])
    func `what someone sets is what they see`(hour: Int, before: Double, isBusy: Bool) {
        for wanted in [20.5, 21, 21.5, 22] {
            let setting = ClimateSetting(mode: .auto, warmTo: wanted, coolTo: 26)
            let told = climate(before, isBusy: isBusy).told(for: setting, at: at(hour), in: house())
            // At night there is nothing to ease until the morning comes near.
            guard let warmTo = told.warmTo, hour > 3 else { #expect(told == setting); continue }
            // Setting it by hand ends what the plan was doing.
            #expect(climate(warmTo, isBusy: false).asWanted(at: at(hour), in: house()).setting?.warmTo == wanted)
        }
    }

    @Test func `an empty house, a paused plan and a plain one are shown as they are`() {
        #expect(climate(18, isBusy: false).asWanted(at: at(12), in: house(isEmpty: true)).setting?.warmTo == 18)
        var paused = climate(20.5, isBusy: false)
        paused.schedule?.isRunning = false
        #expect(paused.asWanted(at: at(12), in: house()) == paused)
        var plain = climate(21, isBusy: false)
        plain.schedule?.plan?.warmUp = nil
        #expect(plain.asWanted(at: at(12), in: house()) == plain)
    }

    @Test func `warming up for hours is not a refusal`() {
        let early = climate(20, isBusy: true).asWanted(at: at(5), in: house())
        #expect(early.refusal(at: at(5), weather: nil) == nil)
        #expect(climate(19, isBusy: true).refusal(at: at(12), weather: nil) != nil)
    }

    @Test func `setting it by hand while it warms up ends that in one go`() {
        var house = house()
        let command = HouseCommand.setTemperature("main", .init(mode: .auto, warmTo: 20.5, coolTo: 26))
        house.climate = [climate(20, isBusy: true)]
        guard case .array(let steps) = command.call(in: house, at: at(6))["sequence"], case .object(let last) = steps.last else {
            Issue.record("It should be one script")
            return
        }
        #expect(steps.count == 3 && last["data"] == .object(["target_temp_low": .number(20), "target_temp_high": .number(26)]))
        house.climate = [climate(20.5, isBusy: false)]
        #expect(command.call(in: house, at: at(12))["type"] == "call_service")
        #expect(command.call(in: nil, at: at(12)) == command.serviceCall)
    }

    private func at(_ hour: Int) -> Date { Date(minuteOfDay: hour * 60) }

    private func climate(_ warmTo: Double, isBusy: Bool) -> Climate {
        let schedule = HeatingSchedule(id: "plan", isRunning: true, plan: plan, askingSince: isBusy ? .distantPast : nil)
        return Climate(
            id: "main", name: "Main", kind: .thermostat, setting: .init(mode: .auto, warmTo: warmTo, coolTo: 26), schedule: schedule
        )
    }

    private func house(isEmpty: Bool = false) -> House {
        var house = House.demo
        house.isEveryoneOut = isEmpty
        return house
    }
}
