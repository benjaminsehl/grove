import Foundation
import Testing
@testable import Home

struct HeatRunsTests {
    private let start = Date(timeIntervalSince1970: 0)

    @Test func `runs join up, are cut to the graph, and leave out the rest`() {
        let moments = [(-20.0, true), (10, true), (20, false), (30, true), (50, false), (90, true)]
            .map { (time: start + $0.0, isHeating: $0.1) }
        let runs = [DateInterval](heating: moments, from: start, to: start + 80)
        #expect(runs == [DateInterval(start: start, duration: 20), DateInterval(start: start + 30, duration: 20)])
        #expect([DateInterval](heating: Array(moments.prefix(1)), from: start, to: start + 5) == [DateInterval(start: start, duration: 5)])
    }
}
