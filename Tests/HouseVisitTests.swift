import Testing
@testable import Home

struct HouseVisitTests {
    @Test func `it does what was asked and waits for the house to confirm`() async throws {
        let service = StubHouseService(.confirms)
        let house = try await HouseVisit(service: service).perform { house in house.room("bedroom").flatMap { house.switching($0, on: false) } }
        #expect(house.room("bedroom")?.isLit == false)
        #expect(await service.commands == [.turnOff(["bedroom.left"])])
    }

    @Test func `a room that is already as asked is left alone`() async throws {
        let service = StubHouseService(.confirms)
        try await HouseVisit(service: service).perform { house in house.room("bedroom").flatMap { house.switching($0, on: true) } }
        #expect(await service.commands.isEmpty)
    }

    @Test func `a scene is done once the house has accepted it`() async throws {
        let service = StubHouseService(.ignores)
        try await HouseVisit(service: service, settling: .milliseconds(10)).perform { _ in .run("bedtime") }
        #expect(await service.commands == [.run("bedtime")])
    }

    @Test func `after a scene it sees the lights the scene changed`() async throws {
        let visit = HouseVisit(service: DemoHouseService(), settling: .milliseconds(10))
        let house = try await visit.perform { _ in .run("leave") }
        #expect(house.rooms.allSatisfy { !$0.isLit })
    }

    @Test(arguments: [StubHouseService.Behavior.ignores, .fails])
    func `it fails when the house doesn't do it`(behavior: StubHouseService.Behavior) async {
        let visit = HouseVisit(service: StubHouseService(behavior), patience: .milliseconds(100))
        await #expect(throws: HomeAssistantError.notConnected) {
            try await visit.perform { house in house.room("bedroom").flatMap { house.switching($0, on: false) } }
        }
    }
}
