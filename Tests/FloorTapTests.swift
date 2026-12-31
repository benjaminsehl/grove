import CoreGraphics
import Foundation
import Testing
@testable import Home

@MainActor
struct FloorTapTests {
    /// A large room on the left of a picture of 100 by 100, and two narrow ones beside it.
    private static let scene: FloorScene = {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let json = """
        {"size": [100, 100], "spaces": [
            {"name": "Kitchen", "outlines": [[[0, 0], [0.6, 0], [0.6, 1], [0, 1]]], "label": [0.3, 0.5]},
            {"name": "Porch", "outlines": [[[0.6, 0], [0.7, 0], [0.7, 1], [0.6, 1]]], "label": [0.65, 0.5]},
            {"name": "Hall", "outlines": [[[0.7, 0], [0.8, 0], [0.8, 1], [0.7, 1]]], "label": [0.75, 0.5]}
        ]}
        """
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try! Data(json.utf8).write(to: folder.appending(path: "floor.json"))
        return try! FloorScene(folder: folder)
    }()

    private func room(x: CGFloat) -> String? {
        Self.scene.room(at: CGPoint(x: x, y: 50), in: CGSize(width: 100, height: 100))
    }

    @Test func `a tap picks the room it is in, large or small`() {
        #expect(room(x: 30) == "Kitchen")
        #expect(room(x: 57) == "Kitchen")
        #expect(room(x: 65) == "Porch")
    }

    @Test func `a tap that just misses picks the nearest room, and far from the house none`() {
        #expect(room(x: 84) == "Hall")
        #expect(room(x: 110) == nil)
    }

    @Test func `a click of the Crown counts once, also when it is still settling`() {
        var steps = CrownSteps()
        // The last three only go halfway and back, which is not a click.
        let up = [0, 0.3, 0.6, 0.8, 1, 1, 0.5, 1.5, 1].map { steps.count(to: $0) }
        #expect(up == [0, 0, 0, 1, 0, 0, 0, 0, 0])
        let back = [4.1, 4, 3.2, 3, 0].map { steps.count(to: $0) }
        #expect(back == [3, 0, -1, 0, -3])
    }

    @Test func `the Crown goes up through the house and passes every room once`() {
        let floors = House.demo.picturedFloors
        let stops = HouseStop.all(on: floors)
        #expect(stops.map(\.floor) == stops.map(\.floor).sorted(by: >))
        #expect(Set(stops.map(\.floor)) == Set(floors.indices))
        #expect(stops.allSatisfy { stop in stops.count { $0 == stop } == 1 })
    }
}
