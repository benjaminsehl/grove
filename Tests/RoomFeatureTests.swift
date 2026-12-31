import Testing
@testable import Home

struct RoomFeatureTests {
    private func features(_ id: Room.ID) throws -> [RoomFeature] {
        try House.demo.features(of: #require(House.demo.room(id)))
    }

    @Test func `a room starts with its lights, two to a row`() throws {
        let bedroom = try #require(House.demo.room("bedroom"))
        let rows = try features("bedroom").compactMap { if case .lights(let lights) = $0 { lights } else { nil } }
        #expect(rows.flatMap(\.self) == bedroom.lights)
        #expect(rows.dropLast().allSatisfy { $0.count == 2 })
    }

    @Test func `a single light has no row of its own`() {
        let room = Room(id: "hall", name: "Hall", lights: [Light(id: "lamp", name: "Lamp", isDimmable: true, state: .off)], scenes: [])
        #expect(House(floors: [Floor(id: "main", name: "Main", rooms: [room])], scenes: []).features(of: room).isEmpty)
    }

    @Test func `a speaker only shows with a song, and a heater with its room`() throws {
        #expect(try features("kitchen").contains { if case .song = $0 { true } else { false } })
        #expect(try !features("gym").contains { if case .song = $0 { true } else { false } })
        #expect(try features("theatre").contains { if case .heater = $0 { true } else { false } })
    }

    @Test func `every row has an identity of its own`() {
        for room in House.demo.rooms {
            let ids = House.demo.features(of: room).map(\.id)
            #expect(Set(ids).count == ids.count)
            let all = House.demo.features(of: room, includesAll: true).map(\.id)
            #expect(Set(all).count == all.count)
        }
    }

    @Test func `a room's own page has everything in it`() {
        let house = House.demo
        for room in house.rooms {
            let ids = Set(house.features(of: room, includesAll: true).map(\.id))
            #expect(ids.isSuperset(of: house.features(of: room).map(\.id)))
            #expect(ids.isSuperset(of: house.climate(in: room).map(\.id)))
            #expect(ids.isSuperset(of: house.speakers(in: room).map(\.id)))
            #expect(ids.isSuperset(of: house.cameras.filter { $0.room == room.id }.map(\.id)))
        }
    }

    @Test func `the thermostat and the cameras stay out of the Home screen's drawer`() {
        let features = House.demo.rooms.flatMap { House.demo.features(of: $0) }
        #expect(!features.contains { if case .thermostat = $0 { true } else if case .camera = $0 { true } else { false } })
    }
}
