import Testing

@testable import Scanner

struct PlaceTests {
    @Test(arguments: [("Main floor", true), ("Basement", true), ("Attic", false), ("Outside", false)])
    func `RoomPlan scans ordinary rooms only`(floor: String, suits: Bool) {
        #expect(Place(building: "Home", floor: floor, room: "Any").suitsRoomPlan == suits)
    }
}
