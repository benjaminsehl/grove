import Foundation
import Testing
@testable import Home

struct ClipCutTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)
    private var recorded: ClosedRange<Date> { now - 1000 ... now }

    @Test func `it starts with the whole event and a little around it`() {
        let event = CameraEvent(id: "a", camera: "den", kind: .person, time: DateInterval(start: now - 100, duration: 20))
        #expect(ClipCut(around: now - 95, event: event, in: recorded).time == DateInterval(start: now - 103, end: now - 77))
    }

    @Test func `it stays within what is recorded`() {
        #expect(ClipCut(around: now - 5, event: nil, in: recorded).time == DateInterval(start: now - 20, end: now))
        #expect(ClipCut(around: now - 1000, event: nil, in: recorded).time.start == now - 1000)
    }

    @Test func `its edges keep their distance`() {
        var cut = ClipCut(around: now - 500, event: nil, in: recorded)
        cut.move(.start, to: now, in: recorded)
        #expect(cut.time.duration == 3)
        cut.move(.end, to: now + 50, in: recorded)
        #expect(cut.time.duration == 300)
        cut.move(.start, to: now - 5000, in: recorded)
        #expect(cut.time.duration == 300)
    }
}
