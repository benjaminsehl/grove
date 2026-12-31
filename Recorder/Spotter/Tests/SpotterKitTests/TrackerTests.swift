import Foundation
import Testing
@testable import SpotterKit

struct TrackerTests {
    private func person(_ x: Double, _ y: Double = 0.4, isSure: Bool = true) -> Sighting {
        Sighting(kind: .person, box: CGRect(x: x, y: y, width: 0.1, height: 0.3), isSure: isSure)
    }

    @Test func someoneWalkingIsOneMoment() {
        var tracker = Tracker(camera: "Porch")
        for step in 0..<10 { tracker.add([person(0.1 + Double(step) * 0.05)], at: Int64(step) * 500) }
        let moments = tracker.news()
        #expect(moments.count == 1)
        #expect(moments.first?.start == 0)
        #expect(moments.first?.end == 4500)
        #expect(moments.first?.path.count == 10)
        #expect(tracker.news().isEmpty)
    }

    @Test func someoneAsleepIsWrittenOnceAMinute() {
        var tracker = Tracker(camera: "Den"), written: [Moment] = []
        for step in 0..<14_400 {
            tracker.add([person(0.4 + Double(step % 3) * 0.01)], at: Int64(step) * 500)
            if step % 10 == 9 { written += tracker.news() }
        }
        #expect(written.count <= 121)
        #expect(written.last?.path.count == 1)
        // Then the child is lifted out, and the end is written although it is less than a minute later.
        let end = Int64(14_410) * 500
        tracker.add([person(0.4)], at: end)
        tracker.add([], at: end + 20_000)
        #expect(tracker.news().map(\.end) == [end])
        #expect(tracker.news().isEmpty)
    }

    @Test func aPathSaysHowLongSomeoneStayed() {
        var tracker = Tracker(camera: "Den")
        for step in 0..<20 { tracker.add([person(step < 15 ? 0.2 : 0.3)], at: Int64(step) * 500) }
        #expect(tracker.news().first?.path.map { $0[0] } == [0, 7000, 7500])
    }

    @Test func aLongPathBeginsAnew() {
        var tracker = Tracker(camera: "Den"), written: [Moment] = []
        for step in 0..<3000 {
            tracker.add([person(step.isMultiple(of: 2) ? 0.3 : 0.4)], at: Int64(step) * 500)
            if step % 10 == 9 { written += tracker.news() }
        }
        #expect(Set(written.map(\.id)).count == 3)
        #expect(written.allSatisfy { $0.path.count <= Tracker.longestPath + 20 })
    }

    @Test func oneSightingIsNotKept() {
        var tracker = Tracker(camera: "Porch")
        tracker.add([person(0.5)], at: 0)
        tracker.add([], at: 500)
        #expect(tracker.news().isEmpty)
    }

    @Test func doubtfulSightingsOnlyContinueAMoment() {
        var tracker = Tracker(camera: "Porch")
        for (step, isSure) in [false, true, true, false].enumerated() {
            tracker.add([person(0.5, isSure: isSure)], at: Int64(step) * 500)
        }
        let moments = tracker.news()
        #expect(moments.map(\.start) == [500])
        #expect(moments.map(\.end) == [1500])
    }

    @Test func twoPeopleStayApart() {
        var tracker = Tracker(camera: "Porch")
        for step in 0..<6 {
            let both = [person(0.1), person(0.8)]
            tracker.add(step.isMultiple(of: 2) ? both : both.reversed(), at: Int64(step) * 500)
        }
        let moments = tracker.news()
        #expect(moments.count == 2)
        #expect(moments.allSatisfy { Set($0.path.map { $0[1] }).count == 1 })
    }

    @Test func hiddenForAMomentIsTheSameVisit() {
        var tracker = Tracker(camera: "Porch")
        for time in [0, 500, 1000, 9000, 9500] as [Int64] { tracker.add([person(0.4)], at: time) }
        #expect(tracker.news().map(\.end) == [9500])
        tracker.add([], at: 30_000)
        for time in [30_500, 31_000, 31_500] as [Int64] { tracker.add([person(0.4)], at: time) }
        #expect(tracker.news().map(\.start) == [30_500])
    }
}
