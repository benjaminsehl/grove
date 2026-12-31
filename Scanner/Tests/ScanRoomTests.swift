import Testing

@testable import Scanner

@MainActor struct ScanRoomTests {
    @Test(arguments: [
        ("Kitchen", "Main", "Main floor", "Kitchen"),
        ("Bedroom", "Upstairs", "Upstairs", "Bedroom"),
        ("Upstairs Landing", nil, "Upstairs", "Landing"),
        ("Home Theatre", "Basement", "Basement", "Theatre"),
    ] as [(String, String?, String, String)])
    func `a room of the house is found by the name the rest of the app uses`(name: String, on: String?, floor: String, room: String) {
        #expect(ScanRoom(named: name, on: on)?.place == Place(building: "Home", floor: floor, room: room))
    }

    @Test func `a name that fits no room, or two, opens nothing`() {
        #expect(ScanRoom(named: "Porch", on: "Outside") == nil)
        #expect(ScanRoom(named: "Attic", on: nil) == nil)
    }
}
