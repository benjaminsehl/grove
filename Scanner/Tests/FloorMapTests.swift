import Testing

@testable import Scanner

@MainActor struct FloorMapTests {
    @Test(arguments: Building.home.floors)
    func `every room in a floor's picture opens a room of its own`(floor: Building.Floor) {
        // A floor doesn't need a picture.
        guard let map = FloorMap.showing(floor.name, of: Building.home.name) else { return }
        let opened = map.spaces.map { $0.room(in: floor.rooms) }
        #expect(!opened.contains(nil))
        #expect(Set(opened).count == opened.count)
    }
}
