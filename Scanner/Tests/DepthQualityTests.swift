import Foundation
import Testing

@testable import Scanner

struct DepthQualityTests {
    private let poor = Data([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1])
    private let good = Data([2, 2, 2, 0])

    @Test func `five poor photos in a row are a problem`() {
        var quality = DepthQuality()
        for _ in 0..<4 { quality.add(poor) }
        #expect(!quality.isPoor)

        quality.add(poor)
        #expect(quality.isPoor)
    }

    @Test func `a good photo clears the problem`() {
        var quality = DepthQuality()
        for _ in 0..<5 { quality.add(poor) }
        quality.add(good)

        #expect(!quality.isPoor)
    }
}
