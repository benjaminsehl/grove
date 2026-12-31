import Foundation
import Testing
@testable import Home

struct TemperatureDayTests {
    private let start = Date(timeIntervalSince1970: 0)

    @Test func `a reading holds until the next one, up to now`() {
        let day = day([(-30, 18), (15, 19)], minutes: 25)
        #expect(day.points.map(\.degrees) == [18, 18, 19, 19])
        #expect(day.points.map { $0.time.timeIntervalSince(start) / 60 } == [0, 10, 20, 25])
        #expect(Set(day.points.map(\.stretch)) == [0])
    }

    @Test func `nothing is drawn before the first reading or while the heater is unreachable`() {
        let day = day([(5, 18), (18, nil), (38, 20)], minutes: 50)
        #expect(day.points.map { $0.time.timeIntervalSince(start) / 60 } == [10, 40, 50])
        #expect(day.points.map(\.stretch) == [0, 1, 1])
    }

    @Test func `a steady day isn't drawn as a cliff`() {
        let steady = day([(0, 18), (20, 18.2)], minutes: 60)
        #expect(steady.extremes == 18...18.2)
        #expect(steady.scale().upperBound - steady.scale().lowerBound == 3)
        let changing = day([(0, 15), (20, 21)], minutes: 60)
        #expect(changing.scale() == 14.5...21.5)
    }

    @Test func `a touch finds the nearest point`() {
        let day = day([(0, 18), (20, 19)], minutes: 60)
        #expect(day.point(nearest: start + 16 * 60)?.degrees == 19)
        #expect(day.point(nearest: start - 600)?.degrees == 18)
    }

    @Test func `an empty day has no points`() {
        let day = day([], minutes: 60)
        #expect(day.points.isEmpty)
        #expect(day.extremes == nil)
    }

    @Test func `the demo house's temperatures end at what each heater measures now`() async throws {
        let demo = DemoHouseService()
        let since = Date.now - 3 * 3600
        let theatre = try await demo.temperatures(of: "theatre.heat", since: since)
        #expect(theatre.first?.time == since)
        #expect(theatre.last?.degrees == 18.4)
        #expect(try await demo.temperatures(of: "guest.heat", since: since).isEmpty)
    }

    private func day(_ readings: [(minute: Double, degrees: Double?)], minutes: Double) -> TemperatureDay {
        TemperatureDay(
            readings.map { TemperatureReading(time: start + $0.minute * 60, degrees: $0.degrees) },
            from: start, to: start + minutes * 60
        )
    }
}
