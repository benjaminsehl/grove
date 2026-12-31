import Foundation
import Testing
@testable import Home

struct HeatingPlanTests {
    private let warm = HeatingPlan.Change(minute: 300, target: HeatingTarget(warmTo: 21))
    private let night = HeatingPlan.Change(minute: 1320, target: HeatingTarget(warmTo: 18))
    private var day: HeatingPlan.Day { HeatingPlan.Day(changes: [warm, night]) }

    @Test func `last night's temperature holds until the first change`() {
        #expect(day.change(at: 0) == night)
        #expect(day.change(at: 300) == warm)
        #expect(day.stretches.map(\.minutes) == [0..<300, 300..<1320, 1320..<1440])
        #expect(day.stretches.map(\.target) == [night.target, warm.target, night.target])
        #expect(HeatingPlan.Day(changes: [.init(minute: 0, target: .off)]).stretches.map(\.minutes) == [0..<1440])
    }

    @Test func `a moved time takes the place of the old one, and the last one can't be removed`() {
        var day = day
        let later = HeatingPlan.Change(minute: 1380, target: night.target)
        day.set(later, replacing: night)
        #expect(day.changes == [warm, later])
        day.set(HeatingPlan.Change(minute: 300, target: .off))
        #expect(day.changes.map(\.target) == [.off, night.target])
        day.remove(later)
        day.remove(day.changes[0])
        #expect(day.changes.count == 1)
    }

    @Test func `a floor that is off by hand says when it heats again, not that it turns off`() {
        let plan = HeatingPlan.demoFloor
        let evening = Date(minuteOfDay: 19 * 60)
        #expect(plan.next(after: evening, weather: nil) == "Off at \((22 * 60).timeOfDay)")
        #expect(plan.next(after: evening, weather: nil, isOff: true) == "28° tomorrow at \((6 * 60).timeOfDay)")
    }

    @Test func `the demo house does what its plan says once that is switched on`() throws {
        var heater = try #require(House.demo.climate.first { $0.id == "main.heat" })
        let noon = Date(minuteOfDay: 12 * 60)
        heater.followPlan(at: noon, weather: .cold)
        #expect(heater.setting?.warmTo == 20)
        heater.schedule?.isRunning = true
        heater.followPlan(at: noon, weather: .cold)
        #expect(heater.setting == ClimateSetting(mode: .auto, warmTo: 21, coolTo: 26))
    }

    @Test func `a heater that doesn't take its plan's temperature says so after two minutes`() throws {
        var heater = try #require(House.demo.climate.first { $0.id == "theatre.heat" })
        let noon = Date(minuteOfDay: 12 * 60)
        heater.setting?.warmTo = 16
        #expect(heater.refusal(at: noon, weather: nil) == nil)
        heater.schedule?.askingSince = noon - 60
        #expect(heater.refusal(at: noon, weather: nil) == nil)
        heater.schedule?.askingSince = noon - 180
        #expect(heater.refusal(at: noon, weather: nil) != nil)
        heater.setting?.warmTo = 19
        #expect(heater.refusal(at: noon, weather: nil) == nil)
    }

    @Test func `a warmer time is when it should be warm, if the heat starts early for it`() {
        #expect(day.changes.map(day.isWarmer) == [true, false])
        var plan = HeatingPlan.demoHouse
        let night = Date(minuteOfDay: 23 * 60)
        #expect(plan.next(after: night, weather: .cold) == "20° tomorrow by \((5 * 60).timeOfDay)")
        plan.warmUp = nil
        #expect(plan.next(after: night, weather: .cold) == "20° tomorrow at \((5 * 60).timeOfDay)")
    }

    @Test func `weekends start as a copy, and go away again`() {
        var plan = HeatingPlan.demoHouse
        plan.setHasWeekends(true)
        #expect(plan.days.count == 6)
        #expect(plan.index(week: .weekends, weather: .mild).map { plan.days[$0].changes } == HeatingPlan.demoHouse.days[1].changes)
        plan.setHasWeekends(false)
        #expect(plan == .demoHouse)
    }

    @Test func `unknown weather counts as cold`() {
        #expect(HeatingPlan.demoHouse.index(week: .weekdays, weather: nil) == 0)
        #expect(HeatingPlan.demoFloor.index(week: .weekdays, weather: .hot) == 0)
    }

    @Test(arguments: [(30.0, 18.0, DayWeather.hot), (24, 10, .hot), (18, 8, .mild), (18, 1, .cold), (12, 8, .cold)])
    func `the forecast says what kind of day it is`(high: Double, low: Double, day: DayWeather) {
        #expect(DayWeather(high: high, low: low) == day)
    }

    @Test func `a heater that has said nothing for hours is stale, unless it is offline anyway`() {
        let reported = Date(timeIntervalSince1970: 0)
        var climate = Climate(id: "a", name: "A", kind: .floor, setting: ClimateSetting(mode: .heat, warmTo: 20), reported: reported)
        #expect(!climate.isStale(at: reported + 3600))
        #expect(climate.isStale(at: reported + 4 * 3600))
        climate.setting = nil
        #expect(!climate.isStale(at: reported + 4 * 3600))
    }
}
