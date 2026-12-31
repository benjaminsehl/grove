import Foundation
import Testing
@testable import Home

struct FavoriteTests {
    private let music = Music(uri: "spotify:playlist:abc", title: "Slow Evenings")

    @Test func `it sets volumes, brings its rooms together, then plays`() {
        let house = House.demo.setting(["living.speaker": .media(.leader("living.speaker"))])
        #expect(house.commands(toPlay: favorite(["kitchen.speaker": 0.3, "gym.speaker": 0.5])) == [
            .setMedia("kitchen.speaker", .volume(0.3)), .setMedia("gym.speaker", .volume(0.5)),
            .setMedia("gym.speaker", .leader("kitchen.speaker")),
            .play(music, on: "kitchen.speaker"), .shuffle("kitchen.speaker", true), .next("kitchen.speaker"),
        ])
    }

    @Test func `a room that leads others leaves them to their music`() {
        var alone = favorite(["kitchen.speaker": 0.3])
        alone.isShuffled = false
        #expect(House.demo.commands(toPlay: alone) == [
            .setMedia("kitchen.speaker", .volume(0.3)), .setMedia("kitchen.speaker", .leader("kitchen.speaker")),
            .play(music, on: "kitchen.speaker"), .shuffle("kitchen.speaker", false),
        ])
    }

    @Test func `a room that nobody else listens with leads, so the others keep playing`() {
        #expect(House.demo.commands(toPlay: favorite(["kitchen.speaker": 0.3, "gym.speaker": 0.5])) == [
            .setMedia("kitchen.speaker", .volume(0.3)), .setMedia("gym.speaker", .volume(0.5)),
            .setMedia("kitchen.speaker", .leader("kitchen.speaker")),
            .setMedia("kitchen.speaker", .leader("gym.speaker")),
            .play(music, on: "gym.speaker"), .shuffle("gym.speaker", true), .next("gym.speaker"),
        ])
    }

    /// The leader leaves last. A room that is about to leave would otherwise take over its music.
    @Test func `rooms from a bigger group leave it one by one, the leader last`() {
        let house = House.demo.setting(["gym.speaker": .media(.leader("kitchen.speaker"))])
        #expect(house.commands(toPlay: favorite(["kitchen.speaker": 0.3, "gym.speaker": 0.5])) == [
            .setMedia("kitchen.speaker", .volume(0.3)), .setMedia("gym.speaker", .volume(0.5)),
            .setMedia("gym.speaker", .leader("gym.speaker")), .setMedia("kitchen.speaker", .leader("kitchen.speaker")),
            .setMedia("gym.speaker", .leader("kitchen.speaker")),
            .play(music, on: "kitchen.speaker"), .shuffle("kitchen.speaker", true), .next("kitchen.speaker"),
        ])
    }

    @Test func `a room that plays along with another leaves that group first`() {
        var favorite = favorite(["living.speaker": 0.2])
        favorite.isShuffled = false
        #expect(House.demo.commands(toPlay: favorite) == [
            .setMedia("living.speaker", .volume(0.2)), .setMedia("living.speaker", .leader("living.speaker")),
            .play(music, on: "living.speaker"), .shuffle("living.speaker", false),
        ])
    }

    @Test func `speakers that don't answer are left out`() {
        #expect(House.demo.commands(toPlay: favorite(["office.speaker": 0.2])).isEmpty)
        let both = favorite(["office.speaker": 0.2, "gym.speaker": 0.4])
        #expect(House.demo.commands(toPlay: both).contains(.play(music, on: "gym.speaker")))
    }

    @Test func `it counts as playing only in exactly its rooms`() {
        var house = House.demo
        for index in house.players.indices { house.players[index].playlist = "Slow Evenings" }
        #expect(house.leader(playing: favorite(["kitchen.speaker": 0.3, "living.speaker": 0.3]))?.id == "kitchen.speaker")
        #expect(house.leader(playing: favorite(["kitchen.speaker": 0.3])) == nil)
    }

    @Test func `what plays now is saved with its rooms and how loud they are`() throws {
        let leader = try #require(House.demo.mainLeader)
        #expect(House.demo.volumes(inGroupOf: leader) == ["kitchen.speaker": 0.25, "living.speaker": 0.3])
    }

    @Test func `its rooms fit under its cover`() {
        #expect(House.demo.roomNames(of: favorite(["kitchen.speaker": 0, "gym.speaker": 0])) == "Kitchen +1")
        let three = favorite(["kitchen.speaker": 0, "gym.speaker": 0, "living.speaker": 0])
        #expect(House.demo.roomNames(of: three) == "Kitchen +2")
    }

    @Test func `music goes to Sonos by its Spotify name, and brings its title along`() {
        let call = HouseCommand.play(music, on: "media_player.den").serviceCall
        #expect(call["service"] == "play_media")
        #expect(call["service_data"] == .object([
            "media_content_type": "music", "media_content_id": "spotify:playlist:abc", "enqueue": "replace",
            "extra": .object(["title": "Slow Evenings"]),
        ]))
    }

    @MainActor
    @Test func `an edit keeps what another phone saved, and a failed one changes nothing`() async throws {
        let service = StubHouseService(.confirms)
        let shelf = MediaShelf(service: service)
        try await service.save(.demo)
        try await shelf.change { $0.save(favorite(["gym.speaker": 0.4])) }
        #expect(shelf.settings.favorites.count == 3)
        #expect(await service.settings == shelf.settings)

        let broken = MediaShelf(service: StubHouseService(.fails))
        await #expect(throws: (any Error).self) { try await broken.change { $0.favorites = MediaSettings.demo.favorites } }
        #expect(broken.settings == MediaSettings())
    }

    @MainActor
    @Test func `one tap sends everything in order, even when a speaker fails`() async throws {
        let service = StubHouseService(.fails)
        let store = HouseStore(service: service)
        Task { await store.run() }
        try await eventually { store.status == .live }
        let favorite = favorite(["kitchen.speaker": 0.3, "gym.speaker": 0.5])
        store.play(favorite)
        #expect(store.starting.favorite == favorite.id)
        try await eventually { await service.commands == House.demo.commands(toPlay: favorite) }
        try await eventually { store.starting.favorite == nil }
        #expect(store.notice != nil)
    }

    private func favorite(_ volumes: [MediaPlayer.ID: Double]) -> Favorite {
        Favorite(name: "Dinner", music: music, volumes: volumes)
    }
}
