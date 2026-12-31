import Foundation
import Testing
@testable import Home

@MainActor
struct FloorChoiceTests {
    @Test func `the app opens on the main floor`() {
        #expect(House.demo.picturedFloor(FloorChoice().floor)?.id == "main")
        #expect(House.demo.picturedFloor("upstairs")?.id == "upstairs")
        #expect(House.demo.picturedFloor("a floor that is gone")?.id == "main")
    }

    @Test(arguments: [(60.0, "basement"), (299, "basement"), (300, nil), (86_400, nil)] as [(TimeInterval, String?)])
    func `a short time away keeps the floor`(away: TimeInterval, expected: String?) {
        let choice = FloorChoice(), left = Date.now
        choice.floor = "basement"
        choice.leave(at: left)
        choice.comeBack(at: left + away)
        #expect(choice.floor == expected)
    }
}
