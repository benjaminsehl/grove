import Testing
@testable import Home

struct HouseControlsTests {
    @Test func `the house has its doors, the car, what is running and the rooms its picture leaves out`() throws {
        let controls = House.demo.controls(for: [try #require(House.demo.room("porch"))])
        #expect(controls.rooms.map(\.id) == ["porch"])
        #expect(controls.doors.map(\.id) == ["hall.door"])
        #expect(controls.car?.id == "car")
        #expect(controls.appliances.map(\.id) == ["dishwasher", "washer", "dryer"])
    }

    @Test func `idle machines are left out`() {
        var house = House.demo
        house.appliances = [.off, .ready, .unknown, .unreachable].enumerated().map { index, state in
            Appliance(id: "\(index)", kind: .washer, state: state)
        }
        #expect(house.controls(for: []).appliances.isEmpty)
    }

    @Test func `a room without lights has no row`() {
        #expect(House.demo.controls(for: [Room(id: "attic", name: "Attic", lights: [], scenes: [])]).rooms.isEmpty)
    }
}
