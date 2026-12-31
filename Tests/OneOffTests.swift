import Foundation
import Testing
@testable import Home

/// Changes to a plan for one date, and what becomes of them.
struct OneOffTests {
    private let morning = HeatingPlan.Change(minute: 360, target: HeatingTarget(warmTo: 21, coolTo: 26))
    private let night = HeatingPlan.Change(minute: 1230, target: HeatingTarget(warmTo: 18, coolTo: 27))
    private let away = HeatingPlan.Away(isOn: false, target: .off, longTarget: .off)
    private var plan: HeatingPlan { HeatingPlan(days: [.init(changes: [morning, night])], away: away) }

    private func date(_ days: Int) -> Date { Calendar.current.date(byAdding: .day, value: days, to: Date(minuteOfDay: 720)) ?? .now }
    private func later(_ minutes: Int) -> HeatingPlan.Change { .init(minute: 360 + minutes, target: morning.target) }

    @Test func `a change for one date leaves the others alone`() {
        var plan = plan
        plan.set(later(60), replacing: morning, only: date(1), weather: nil)
        #expect(plan.day(on: date(1), weather: nil)?.changes == [later(60), night])
        #expect(plan.day(on: date(2), weather: nil)?.changes == [morning, night])
        #expect(plan.days == self.plan.days)
    }

    @Test func `the same change on three dates becomes the usual`() {
        var plan = plan
        plan.set(later(60), replacing: morning, only: date(1), weather: nil)
        plan.set(later(50), replacing: morning, only: date(2), weather: nil)
        #expect(plan.days == self.plan.days)
        plan.set(later(60), replacing: morning, only: date(3), weather: nil)
        #expect(plan.days[0].changes == [later(60), night])
        #expect(plan.corrections.isEmpty)
    }

    @Test func `changing one date three times is still one date`() {
        var plan = plan
        plan.set(later(60), replacing: morning, only: date(1), weather: nil)
        plan.set(later(65), replacing: later(60), only: date(1), weather: nil)
        plan.set(later(70), replacing: later(65), only: date(1), weather: nil)
        #expect(plan.days == self.plan.days)
        #expect(plan.corrections == [.init(date: HeatingPlan.key(for: date(1)), usual: morning, wanted: later(70))])
    }

    @Test func `putting a date back to the usual leaves nothing behind`() {
        var plan = plan
        plan.set(later(60), replacing: morning, only: date(1), weather: nil)
        plan.set(morning, replacing: later(60), only: date(1), weather: nil)
        #expect(plan == self.plan)
    }

    @Test func `a date's own time can become the usual`() {
        var plan = plan
        plan.set(later(60), replacing: morning, only: date(1), weather: nil)
        plan.set(later(90), replacing: later(60), from: date(1), weather: nil)
        #expect(plan == HeatingPlan(days: [.init(changes: [later(90), night])], away: away))
    }

    @Test func `a time can be left out once, or for good`() {
        var plan = plan
        plan.remove(night, only: date(1), weather: nil)
        #expect(plan.day(on: date(1), weather: nil)?.changes == [morning])
        #expect(plan.day(on: date(2), weather: nil)?.changes == [morning, night])
        plan.set(later(60), replacing: morning, from: date(1), weather: nil)
        #expect(plan.days[0].changes == [later(60), night])
        plan.remove(night, from: date(1), weather: nil)
        #expect(plan.days[0].changes == [later(60)])
    }

    @Test func `old dates are forgotten`() {
        var plan = plan
        plan.oneOffs = [.init(date: "2020-01-01", changes: [night])]
        plan.set(later(60), replacing: morning, only: date(1), weather: nil)
        #expect(plan.oneOffs.map(\.date) == [HeatingPlan.key(for: date(1))])
    }

    @Test func `each time is shown on the date that it comes next`() {
        let noon = Date(minuteOfDay: 720)
        let upcoming = plan.upcoming(after: noon, weather: nil)
        #expect(upcoming.map(\.change) == [morning, night])
        #expect(upcoming.map { HeatingPlan.key(for: $0.date) } == [HeatingPlan.key(for: date(1)), HeatingPlan.key(for: noon)])
    }

    @Test func `the steps cross midnight without a gap`() {
        let start = Date(minuteOfDay: 1080)
        let steps = plan.steps(from: start, to: start + 18 * 3600, weather: nil)
        #expect(steps.first?.time == start)
        #expect(steps.last?.time == start + 18 * 3600)
        #expect(steps.map { $0.target.warmTo } == [21, 21, 18, 18, 18, 18, 21, 21])
        #expect(zip(steps.dropFirst().striding(by: 2), steps.dropFirst(2).striding(by: 2)).allSatisfy { $0.time == $1.time })
    }
}

private extension Sequence {
    func striding(by count: Int) -> [Element] {
        enumerated().filter { $0.offset % count == 0 }.map(\.element)
    }
}
