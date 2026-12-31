import Foundation
import Testing
@testable import Home

/// Turning a whole floor on or off.
@MainActor
struct FloorTests {
    @Test func `a floor switch names every light that answers, and nothing else`() async throws {
        let service = StubHouseService(.confirms)
        let store = HouseStore(service: service)
        let following = Task { await store.run() }
        defer { following.cancel() }
        try await eventually { store.status == .live }
        let upstairs = try #require(store.house?.floors.first { $0.id == "upstairs" })
        let lights = [
            "bedroom.ceiling", "bedroom.left", "bathroom.main", "bathroom.mirror", "landing.pendant", "library.lamp", "bunk.lamp", "guest.lamp",
        ]
        // At noon, because at night some of them stay off.
        let noon = Calendar.current.startOfDay(for: .now) + 12 * 3600
        #expect(store.house?.turningOn(upstairs.reachableLights, at: noon)?.expectedStates.keys.sorted() == lights.sorted())
        store.turnOn(upstairs)
        try await eventually { store.house?.room("bathroom")?.isLit == true }
        store.turnOff(upstairs)
        try await eventually { await service.commands.last == .turnOff(lights) }
        try await eventually { store.house?.rooms.first { $0.id == "bedroom" }?.isLit == false }
        #expect(store.house?.room("kitchen")?.isLit == true)
    }

    @Test(arguments: ["basement_landing", "craft_room", "gym", "theatre", "office"])
    func `a floor can't reach the power relay in a room`(room: String) {
        let relay = "light.\(room)_govee_power_relay"
        let floor = floor(
            room: room,
            lights: [
                relay: Fixtures.light("on"),
                "light.\(room)_1": Fixtures.light("on"),
                "light.\(room)_2": Fixtures.light("on"),
                "light.\(room)_pair": group("light.\(room)_1", relay),
                "light.\(room)_outer": group("light.\(room)_pair", "light.\(room)_2"),
            ]
        )
        #expect(floor?.reachableLights.map(\.id).sorted() == ["light.\(room)_1", "light.\(room)_2"])
    }

    private func group(_ members: String...) -> EntityState {
        Fixtures.light("on", ["entity_id": .strings(members)])
    }

    /// The only floor of a house with these lights in one room.
    private func floor(room: String, lights: [String: EntityState]) -> Floor? {
        let registry = Registry(
            floors: [.init(floor_id: "floor", name: "Floor", level: 0)],
            areas: [.init(area_id: room, name: room, floor_id: "floor")],
            devices: [],
            entities: lights.keys.sorted().map {
                .init(
                    entity_id: $0, name: $0, original_name: nil, device_id: nil, area_id: room, hidden_by: nil,
                    entity_category: nil, platform: nil
                )
            }
        )
        return HouseBlueprint(registry: registry, states: lights).house(from: lights).floors.first
    }
}
