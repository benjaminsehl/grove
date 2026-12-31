import Foundation
import Testing
@testable import Home

@MainActor
struct HouseStoreTests {
    @Test func `a change shows at once and stays when the house confirms it`() async throws {
        let store = try await HouseStore.live(StubHouseService(.confirms))
        async let change: Void = store.perform(.turnOff(["kitchen.pendants"]))
        await change
        try await eventually { !store.isPending("kitchen.pendants") }
        #expect(try light("kitchen.pendants", in: store).state == .off)
        #expect(store.notice == nil)
    }

    @Test func `reading the house again never looks offline`() async throws {
        let store = try await HouseStore.live(HangingUpHouse())
        await store.readAgain()
        try await eventually { store.house?.floors.isEmpty == true }
        #expect(store.status == .live)
    }

    @Test func `a light that never answers springs back and says so`() async throws {
        let store = try await HouseStore.live(StubHouseService(.ignores))
        let change = Task { await store.perform(.turnOff(["kitchen.pendants"])) }
        try await eventually { try light("kitchen.pendants", in: store).state == .off }
        await change.value
        #expect(try light("kitchen.pendants", in: store).state == .on(brightness: 0.8))
        #expect(store.notice == "Island Pendants didn’t respond")
    }

    @Test func `a failed command springs back and says so`() async throws {
        let store = try await HouseStore.live(StubHouseService(.fails))
        await store.perform(.dim(["kitchen.pendants"], to: 0.1))
        #expect(try light("kitchen.pendants", in: store).state == .on(brightness: 0.8))
        #expect(store.notice == "Island Pendants couldn’t be changed")
        await store.perform(.run("bedtime"))
        #expect(store.notice == "That scene couldn’t run")
    }

    @Test func `a room switch turns off only what is on, and on only what answers`() async throws {
        let service = StubHouseService(.confirms)
        let store = try await HouseStore.live(service)
        store.toggle(try #require(store.house?.room("bedroom")))
        try await eventually { await service.commands == [.turnOff(["bedroom.left"])] }
        try await eventually { store.house?.room("bedroom")?.isLit == false }
        store.toggle(try #require(store.house?.room("bedroom")))
        try await eventually { await service.commands.last?.expectedStates["bedroom.left"] != nil }
    }

    @Test func `a room slider dims what is on, wakes a dark room, and ends at off`() async throws {
        let service = StubHouseService(.confirms, house: House.demo.setting(["living.pendant": .light(.unreachable)]))
        let store = try await HouseStore.live(service)
        store.dim(try #require(store.house?.room("bedroom")), to: 0.6)
        try await eventually { await service.commands.last == .dim(["bedroom.left"], to: 0.6) }
        store.dim(try #require(store.house?.room("living")), to: 0.5)
        try await eventually { await service.commands.last == .dim(["living.lamp", "living.shelf"], to: 0.5) }
        try await eventually { store.house?.room("living")?.brightness == 0.5 }
        store.dim(try #require(store.house?.room("living")), to: 0)
        try await eventually { await service.commands.last == .turnOff(["living.lamp", "living.shelf"]) }
    }

    @Test func `a new temperature shows at once, and springs back when the heater never answers`() async throws {
        let store = try await HouseStore.live(StubHouseService(.ignores))
        let theatre = try climate("theatre.heat", in: store)
        let change = Task {
            await store.perform(.setTemperature(theatre.id, ClimateSetting(mode: .heat, warmTo: 21)))
        }
        try await eventually { try climate("theatre.heat", in: store).setting?.warmTo == 21 }
        await change.value
        #expect(try climate("theatre.heat", in: store) == theatre)
        #expect(store.notice == "Theatre didn’t respond")
    }

    @Test func `the schedule only changes when it is switched`() async throws {
        let service = StubHouseService(.confirms)
        let store = try await HouseStore.live(service)
        #expect(await service.commands.isEmpty)
        store.setSchedule(try #require(try climate("main.heat", in: store).schedule), isRunning: true)
        try await eventually { try climate("main.heat", in: store).schedule?.isRunning == true }
        #expect(await service.commands == [.setSchedule("main.schedule", isRunning: true)])
    }

    @Test func `a saved plan shows once the house has it, and a failed one says so`() async throws {
        let store = try await HouseStore.live(DemoHouseService())
        try await store.save(.demoBaseboard, for: try climate("main.heat", in: store))
        try await eventually { try climate("main.heat", in: store).schedule?.plan == .demoBaseboard }
        await #expect(throws: (any Error).self) {
            let store = try await HouseStore.live(StubHouseService(.fails))
            try await store.save(.demoBaseboard, for: try climate("main.heat", in: store))
        }
    }

    @Test func `a door that never answers goes back to locked and says so`() async throws {
        let service = StubHouseService(.ignores)
        let store = try await HouseStore.live(service)
        let door = try #require(store.house?.doors.first)
        store.unlock(door)
        try await eventually { store.isPending(door.id) }
        try await eventually { store.notice == "Front Door didn’t respond" }
        #expect(store.house?.doors == [door])
        #expect(await service.commands == [.unlock(door.id)])
    }

    @Test func `a heated floor keeps its temperature when it is switched on`() async throws {
        let store = try await HouseStore.live(StubHouseService(.confirms))
        store.setMode(.heat, of: try climate("bathroom.floor", in: store))
        try await eventually {
            try climate("bathroom.floor", in: store).setting == ClimateSetting(mode: .heat, warmTo: 28)
        }
    }

    @Test func `changing both temperatures quickly keeps both changes`() async throws {
        let service = StubHouseService(.ignores)
        let store = try await HouseStore.live(service)
        store.setTemperature(of: "main.heat", warmTo: 21)
        try await eventually { try climate("main.heat", in: store).setting?.warmTo == 21 }
        store.setTemperature(of: "main.heat", coolTo: 25)
        let both = ClimateSetting(mode: .auto, warmTo: 21, coolTo: 25)
        try await eventually { await service.commands.last == .setTemperature("main.heat", both) }
    }

    @Test func `the last known house is there before any connection`() throws {
        let archive = HouseArchive(file: .temporaryDirectory.appending(path: "\(UUID()).json"))
        defer { archive.delete() }
        archive.save(.demo)
        #expect(HouseStore(service: StubHouseService(.ignores), archive: archive).house == .demo)
    }

    private func light(_ id: Light.ID, in store: HouseStore) throws -> Light {
        try #require(store.house?.lights.first { $0.id == id })
    }

    private func climate(_ id: Climate.ID, in store: HouseStore) throws -> Climate {
        try #require(store.house?.climate.first { $0.id == id })
    }
}

/// Has another house each time it is read again: first the demo, then an empty one.
private actor HangingUpHouse: HouseService {
    private var continuation: AsyncThrowingStream<House, any Error>.Continuation?
    private var isEmpty = false

    nonisolated func houses() -> AsyncThrowingStream<House, any Error> {
        AsyncThrowingStream { continuation in Task { await self.open(continuation) } }
    }

    func perform(_ command: HouseCommand) async throws {}

    func hangUp() {
        isEmpty = true
        continuation?.finish(throwing: CancellationError())
    }

    private func open(_ continuation: AsyncThrowingStream<House, any Error>.Continuation) {
        self.continuation = continuation
        continuation.yield(isEmpty ? House(floors: [], scenes: []) : .demo)
    }

    @Test(arguments: [("dinner", "kitchen.speaker", "Slow Evenings"), ("workout", "gym.speaker", "Heavy Days")])
    func `a scene in the demo house starts its music`(scene: String, speaker: String, playlist: String) async throws {
        let service = DemoHouseService()
        var houses = service.houses().makeAsyncIterator()
        _ = try await houses.next()
        try await service.perform(.run(scene))
        let player = try #require(try await houses.next()?.players.first { $0.id == speaker })
        #expect(player.state == .playing && player.playlist == playlist)
    }

    @Test func `the demo house's projector warms up before it shows a picture`() async throws {
        let service = DemoHouseService()
        var houses = service.houses().makeAsyncIterator()
        _ = try await houses.next()
        try await service.perform(.setProjector("theatre.projector", isOn: true))
        #expect(try await houses.next()?.projector?.change == .warming)
        let warm = try await houses.next()?.projector
        #expect(warm?.state == .on && warm?.change == nil)
    }
}
