import Foundation
import Testing
@testable import Home

struct WarmUpTests {
    @Test func `it starts from what was measured, and never too early`() {
        let warmUp = WarmUp()
        #expect(warmUp.minutes(from: 17.5, to: 21) == 113)
        #expect(warmUp.minutes(from: 20.5, to: 21) == nil)
        #expect(warmUp.minutes(from: 5, to: 21) == 300)
    }

    @Test func `it learns that a house takes longer`() {
        var warmUp = WarmUp()
        for day in 0..<8 { warmUp.learn(from: night(day, degrees: day % 2 == 0 ? 2 : 3, perDegree: 50)) }
        #expect(warmUp.examples.count == 8)
        let minutes = warmUp.minutes(from: 17.5, to: 21) ?? 0
        #expect(minutes > 125 && minutes < 160)
        #expect(warmUp.differs(from: WarmUp()))
    }

    @Test func `it takes in each warm-up once`() {
        var warmUp = WarmUp()
        warmUp.learn(from: night(1, degrees: 2, perDegree: 40))
        let once = warmUp
        warmUp.learn(from: night(1, degrees: 2, perDegree: 40))
        #expect(warmUp == once)
        #expect(!warmUp.differs(from: once))
    }

    @Test func `it ignores warm-ups that it didn't see whole, and small ones`() {
        var warmUp = WarmUp()
        let whole = night(1, degrees: 3, perDegree: 40)
        warmUp.learn(from: whole.filter(\.isHeating))
        warmUp.learn(from: whole.map { $0.degrees == 19 ? TemperatureReading(time: $0.time, degrees: nil) : $0 })
        warmUp.learn(from: night(2, degrees: 0.4, perDegree: 40))
        #expect(warmUp == WarmUp())
    }

    @Test func `one strange day hardly matters`() {
        var warmUp = WarmUp()
        warmUp.learn(from: night(1, degrees: 1, perDegree: 280))
        #expect((warmUp.minutes(from: 17.5, to: 21) ?? 0) < 170)
    }

    /// A night at 17.5° and then a warm-up, a reading for every tenth of a degree.
    private func night(_ day: Int, degrees: Double, perDegree: Double) -> [TemperatureReading] {
        let start = Date(timeIntervalSince1970: 1_798_000_000 + Double(day) * 86400)
        let rise = (0...Int((degrees * 10).rounded())).map { step in
            TemperatureReading(
                time: start + Double(step) * perDegree * 6, degrees: ((17.5 + Double(step) / 10) * 10).rounded() / 10, isHeating: true
            )
        }
        let end = TemperatureReading(time: (rise.last?.time ?? start) + 60, degrees: 17.5 + degrees)
        return [TemperatureReading(time: start - 3600, degrees: 17.5)] + rise + [end]
    }
}
