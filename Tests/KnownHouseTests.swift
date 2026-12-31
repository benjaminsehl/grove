import Testing
@testable import Home

struct KnownHouseTests {
    @Test func `only the lights are read again`() {
        let known = KnownHouse(house: .demo)
        let house = known.house(from: ["kitchen.pendants": Fixtures.light("off")])
        #expect(known.entityIDs == House.demo.lights.map(\.id))
        #expect(house.lights.first { $0.id == "kitchen.pendants" }?.state == .off)
        #expect(house.lights.first { $0.id == "kitchen.counter" }?.state == .unreachable)
        #expect(house.scenes == House.demo.scenes)
        #expect(house.climate == House.demo.climate)
    }

    @Test func `a known house is followed without reading every device`() async throws {
        let fake = try FakeHomeAssistant()
        let server = try #require(Server(address: "127.0.0.1:\(try await fake.start())", token: FakeHomeAssistant.token))
        let den = Room(id: "den", name: "Den", lights: [
            Light(id: "light.den", name: "Downlights", isDimmable: true, state: .off),
        ], scenes: [])
        let known = House(floors: [Floor(id: "ground", name: "Ground", rooms: [den])], scenes: [])
        let visit = HouseVisit(service: HomeAssistantService(server: server, known: known))
        #expect(try await visit.house().lights.map(\.state) == [.on(brightness: 0.2)])
    }
}
