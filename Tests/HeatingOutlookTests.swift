import Foundation
import Testing
@testable import Home

struct HeatingOutlookTests {
    private let evening = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 21)) ?? .now
    private let plan = HeatingPlan(
        days: [.init(changes: [
            .init(minute: 360, target: .init(warmTo: 21, coolTo: 26)), .init(minute: 1230, target: .init(warmTo: 18, coolTo: 27)),
        ])],
        away: .init(isOn: false, target: .off, longTarget: .off), warmUp: WarmUp()
    )

    @Test func `the heat starts early and the house is warm on time`() throws {
        let outlook = try outlook(plan)
        let start = try #require(outlook.start)
        #expect(start < morning(6) && start >= morning(3))
        #expect(outlook.points.first { $0.time >= morning(6) }?.degrees ?? 0 > 20)
        #expect(outlook.points.contains { $0.isHeating && $0.time > start && $0.time < morning(6) })
        #expect(outlook.points.last?.time == evening + HeatingOutlook.length)
    }

    @Test func `without early starts it is still cold at the time itself`() throws {
        var plan = plan
        plan.warmUp = nil
        let outlook = try outlook(plan)
        #expect(outlook.start == nil)
        #expect(outlook.points.first { $0.time >= morning(6) }?.degrees ?? 99 < 19)
    }

    @Test func `a heater set by hand keeps that until the next time`() throws {
        let outlook = try outlook(plan, warmTo: 19)
        #expect(outlook.start == nil)
        #expect(outlook.points.filter { $0.time < morning(6) }.map(\.degrees).min() ?? 0 > 18.2)
        #expect(outlook.points.contains { $0.isHeating && $0.time >= morning(6) })
    }

    @Test func `a change for tomorrow moves the start`() throws {
        var plan = plan
        let old = plan.days[0].changes[0]
        // Set directly, because the plan forgets dates that are over.
        plan.oneOffs = [.init(date: "2026-12-30", changes: [.init(minute: 480, target: old.target), plan.days[0].changes[1]])]
        let start = try #require(try outlook(plan).start)
        #expect(start > morning(6) && start < morning(8))
    }

    @Test func `too little or no news means no forecast`() {
        #expect(HouseHeat(after: readings(hours: 6), outside: outside, until: evening) == nil)
        let silent = readings(hours: 48) + [TemperatureReading(time: evening - 60, degrees: nil)]
        #expect(HouseHeat(after: silent, outside: outside, until: evening) == nil)
        #expect(HouseHeat(after: readings(hours: 48), outside: OutsideHours([], latitude: 0, longitude: 0), until: evening) == nil)
    }

    @Test func `the sun is up at noon and down at midnight`() {
        let hours = OutsideHours([.init(time: evening, degrees: 0, clouds: 0)], latitude: 52, longitude: 0)
        // The highest sun that day is at 12:02 UTC, 14.7° up.
        let noon = Date(timeIntervalSince1970: 1_798_545_720)
        #expect(abs(hours.sun(at: noon) - 0.254) < 0.01)
        #expect(hours.sun(at: noon + 12 * 3600) == 0)
    }

    @Test func `hours in between are in between`() {
        let hours = OutsideHours([.init(time: evening + 3600, degrees: 4), .init(time: evening, degrees: 2)], latitude: 0, longitude: 0)
        #expect(hours.hour(at: evening + 1800)?.degrees == 3)
        #expect(hours.hour(at: evening - 1800)?.degrees == 2)
        #expect(hours.hour(at: evening + 7200)?.degrees == 4)
        #expect(hours.weather(on: evening) == nil)
        #expect(outside.weather(on: evening) == .cold)
    }

    private func morning(_ hour: Int) -> Date { evening + Double(3 + hour) * 3600 }

    private var outside: OutsideHours {
        OutsideHours((-72...48).map { .init(time: evening + Double($0) * 3600, degrees: 0) }, latitude: 52, longitude: 0)
    }

    private func readings(hours: Int) -> [TemperatureReading] {
        // On for a quarter of the time, which is about what keeps it at 21° when it freezes.
        (0..<hours * 4).map { quarter in
            TemperatureReading(time: evening - Double(hours) * 3600 + Double(quarter) * 900, degrees: 20.8, isHeating: quarter % 4 == 0)
        }
    }

    private func outlook(_ plan: HeatingPlan, warmTo: Double = 18) throws -> HeatingOutlook {
        let house = try #require(HouseHeat(after: readings(hours: 48), outside: outside, until: evening))
        return HeatingOutlook(plan, in: house, warmTo: warmTo, isHeating: false, outside: outside, weather: .cold, from: evening)
    }
}
