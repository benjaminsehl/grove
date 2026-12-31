import Testing
@testable import Home

struct HouseTileTests {
    @Test func `with nothing chosen, a widget has rooms and the everyday scenes`() {
        #expect(ids(limit: 4) == ["room.bedroom", "scene.arrive", "scene.leave", "scene.bedtime"])
        #expect(ids(limit: 8).count == 8)
    }

    @Test func `chosen rooms come first, then scenes, including a room's own`() {
        #expect(ids(rooms: ["kitchen"], scenes: ["movie", "focus"], limit: 4) == ["room.kitchen", "scene.movie", "scene.focus"])
        #expect(ids(rooms: ["kitchen", "gym"], scenes: ["focus"], limit: 2) == ["room.kitchen", "room.gym"])
    }

    @Test func `rooms and scenes that are gone are left out`() {
        #expect(ids(rooms: ["attic", "gym"], scenes: ["party"], limit: 4) == ["room.gym"])
    }

    private func ids(rooms: [Room.ID] = [], scenes: [HouseScene.ID] = [], limit: Int) -> [HouseTile.ID] {
        House.demo.tiles(rooms: rooms, scenes: scenes, limit: limit).map(\.id)
    }
}
