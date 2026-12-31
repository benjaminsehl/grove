import Foundation
import Testing
@testable import Home

struct CloseUpTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)
    private var path: [Sighting] {
        [
            Sighting(time: now, box: CGRect(x: 0.2, y: 0.3, width: 0.1, height: 0.3)),
            Sighting(time: now + 10, box: CGRect(x: 0.6, y: 0.3, width: 0.1, height: 0.3)),
        ]
    }

    @Test func `it moves along between two sightings, and stays at the first and last`() throws {
        #expect(try #require(CloseUp(of: path, at: now - 3)).middle.x.isClose(to: 0.25))
        #expect(try #require(CloseUp(of: path, at: now + 5)).middle.x.isClose(to: 0.45))
        #expect(try #require(CloseUp(of: path, at: now + 20)).middle.x.isClose(to: 0.65))
        #expect(CloseUp(of: [], at: now) == nil)
    }

    @Test func `it comes closer to someone small, but never too close or further away`() throws {
        #expect(try #require(CloseUp(of: path, at: now)).scale == 2)
        let small = [Sighting(time: now, box: CGRect(x: 0.5, y: 0.5, width: 0.02, height: 0.05))]
        #expect(try #require(CloseUp(of: small, at: now)).scale == 2.5)
        let large = [Sighting(time: now, box: CGRect(x: 0, y: 0, width: 0.9, height: 1))]
        #expect(try #require(CloseUp(of: large, at: now)).scale == 1)
    }

    @Test func `the picture's edges stay outside`() {
        var closeUp = CloseUp()
        #expect(closeUp.offset(in: CGSize(width: 100, height: 100)) == .zero)
        closeUp.scale = 2
        closeUp.middle = CGPoint(x: 0, y: 1)
        #expect(closeUp.offset(in: CGSize(width: 100, height: 100)) == CGSize(width: 50, height: -50))
    }
}

private extension CGFloat {
    func isClose(to other: CGFloat) -> Bool { (self - other).magnitude < 0.0001 }
}
