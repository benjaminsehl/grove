import Testing
@testable import Home

struct HouseRoomsTests {
    let house = House.demo

    @Test(arguments: [("theatre", ["theatre.heat"]), ("kitchen", [])])
    func `a room has its own heaters`(id: String, heaters: [String]) throws {
        let room = try #require(house.room(id))
        #expect(house.climate(in: room).map(\.id) == heaters)
    }

    @Test func `a room has its TV and speaker, but not the theatre's devices`() throws {
        let living = try #require(house.room("living"))
        #expect(house.screens(in: living).map(\.id) == ["living.tv"])
        #expect(house.speakers(in: living).map(\.id) == ["living.speaker"])
        let theatre = try #require(house.room("theatre"))
        #expect(house.screens(in: theatre).isEmpty)
    }

    @Test func `a heated floor doesn't say how warm the room is`() throws {
        let hall = try #require(house.room("hall"))
        #expect(house.temperature(in: hall) == nil)
        let theatre = try #require(house.room("theatre"))
        #expect(house.temperature(in: theatre) == 18.4)
        #expect(house.temperature == 21)
    }

    @Test func `a fan says how warm a room without a heater is`() throws {
        var house = house
        house.climate = []
        let gym = try #require(house.room("gym"))
        #expect(house.temperature(in: gym) == 21.2)
    }
}
