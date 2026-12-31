import Foundation
import Testing
@testable import Home

@MainActor
struct LightDragTests {
    @Test func `every step shows at once, and the house gets fewer of them but always the last`() async throws {
        let service = StubHouseService(.confirms)
        let store = try await HouseStore.live(service)
        let drag = LightDrag(try lights(["living.lamp"], in: store), in: store, pause: .milliseconds(50))
        for step in 1...50 {
            drag.move(to: Double(step) / 100)
            #expect(try level("living.lamp", in: store) == Double(step) / 100)
            try await Task.sleep(for: .milliseconds(4))
        }
        drag.end()
        try await eventually { await service.commands.last == .dim(["living.lamp"], to: 0.5) }
        let count = await service.commands.count
        #expect(count > 2 && count < 15, "\(count) commands for 50 steps")
    }

    @Test func `late news of an earlier step doesn't move the light while a finger holds it, or just after`() async throws {
        let service = StubHouseService(.ignores)
        let store = try await HouseStore.live(service)
        let drag = LightDrag(try lights(["kitchen.pendants"], in: store), in: store, pause: .zero)
        drag.move(to: 0.3)
        await service.report(.dim(["kitchen.pendants"], to: 0.7))
        try await Task.sleep(for: .milliseconds(20))
        #expect(try level("kitchen.pendants", in: store) == 0.3)
        drag.end()
        try await eventually { await service.commands.count == 2 }
        // The light passes the level where the finger ended before older news arrives.
        await service.report(.dim(["kitchen.pendants"], to: 0.3))
        await service.report(.dim(["kitchen.pendants"], to: 0.6))
        try await Task.sleep(for: .milliseconds(10))
        #expect(try level("kitchen.pendants", in: store) == 0.3)
        await service.report(.dim(["kitchen.pendants"], to: 0.3))
        try await Task.sleep(for: .milliseconds(400))
        #expect(try level("kitchen.pendants", in: store) == 0.3)
        #expect(store.notice == nil)
    }

    @Test func `a light that never answers a drag springs back and says so`() async throws {
        let store = try await HouseStore.live(StubHouseService(.ignores))
        let drag = LightDrag(try lights(["kitchen.pendants"], in: store), in: store)
        drag.move(to: 0.2)
        drag.end()
        try await eventually { store.notice == "Island Pendants didn’t respond" }
        #expect(try level("kitchen.pendants", in: store) == 0.8)
    }

    @Test func `dragging through dark and back dims the same lights`() async throws {
        let service = StubHouseService(.confirms)
        let store = try await HouseStore.live(service)
        let room = try #require(store.house?.room("bedroom"))
        let drag = LightDrag(room.lights, in: store, pause: .zero)
        drag.move(to: 0)
        #expect(store.house?.room("bedroom")?.isLit == false)
        drag.move(to: 0.4)
        drag.end()
        try await eventually { await service.commands.last == .dim(["bedroom.left"], to: 0.4) }
    }

    @Test func `a tap right after a drag wins`() async throws {
        let service = StubHouseService(.confirms)
        let store = try await HouseStore.live(service)
        let drag = LightDrag(try lights(["kitchen.pendants"], in: store), in: store, pause: .zero)
        drag.move(to: 0.4)
        drag.end()
        try await eventually { await !service.commands.isEmpty }
        store.toggle(try lights(["kitchen.pendants"], in: store)[0])
        try await eventually { try level("kitchen.pendants", in: store) == nil }
        try await Task.sleep(for: .milliseconds(100))
        #expect(await service.commands.last == .turnOff(["kitchen.pendants"]))
        #expect(try level("kitchen.pendants", in: store) == nil)
    }

    private func lights(_ ids: [Light.ID], in store: HouseStore) throws -> [Light] {
        try #require(store.house).lights.filter { ids.contains($0.id) }
    }

    private func level(_ id: Light.ID, in store: HouseStore) throws -> Double? {
        try lights([id], in: store).first?.state.brightness
    }
}
