import Foundation
import Testing
@testable import Home

struct MusicTests {
    private let reported = Date(timeIntervalSince1970: 1_000)

    @Test func `a song moves on between reports, but not while paused or past its end`() {
        let progress = SongProgress(duration: 200, position: 60, reported: reported)
        #expect(progress.elapsed(at: reported + 30, isPlaying: true) == 90)
        #expect(progress.elapsed(at: reported + 30, isPlaying: false) == 60)
        #expect(progress.elapsed(at: reported + 999, isPlaying: true) == 200)
        // The server's clock can be a little ahead of the phone's.
        #expect(progress.elapsed(at: reported - 5, isPlaying: true) == 60)
    }

    @Test(arguments: zip(
        ["1970-01-01T00:16:40.250000+00:00", "1970-01-01T00:16:40+00:00"], [1_000.25, 1_000]
    ))
    func `progress is read with or without a fraction of a second`(time: String, seconds: Double) throws {
        let progress = try #require(SongProgress(song(duration: 200, at: time)))
        #expect(abs(progress.reported.timeIntervalSince1970 - seconds) < 0.01)
        #expect(progress.duration == 200)
        #expect(progress.position == 60)
    }

    @Test func `radio has no progress`() {
        #expect(SongProgress(song(duration: 0, at: "1970-01-01T00:16:40+00:00")) == nil)
        #expect(SongProgress(EntityState(state: "playing", attributes: [:])) == nil)
    }

    @Test(arguments: zip(
        ["/api/cover?token=t&cache=1", "https://covers.example.com/1.jpg"],
        ["http://10.0.0.2:8123/api/cover?token=t&cache=1", "https://covers.example.com/1.jpg"]
    ))
    func `covers on the server get its address, and others keep theirs`(picture: String, expected: String) throws {
        let socket = try #require(URL(string: "ws://10.0.0.2:8123/api/websocket"))
        var house = House(floors: [], scenes: [])
        house.players = [MediaPlayer(id: "a", name: "A", kind: .speaker, artwork: URL(string: picture))]
        let found = house.findingArtwork(at: try #require(Server.webURL(for: socket)))
        #expect(found.players.first?.artwork?.absoluteString == expected)
    }

    @Test func `a group is named by its speakers until there are too many`() throws {
        var house = House.demo
        #expect(house.groupName(of: try #require(house.mainLeader)) == "Kitchen and Living Room")
        // The office speaker is offline, so these three are all there is.
        house = house.setting(["gym.speaker": .media(.leader("kitchen.speaker"))])
        #expect(house.groupName(of: try #require(house.mainLeader)) == "Everywhere")
    }

    @MainActor
    @Test func `when the leader leaves, the group is followed through the speaker that stays`() async throws {
        let (store, service) = try await demoStore()
        let leader = try #require(store.house?.mainLeader)
        #expect(store.toggle(leader, inGroupOf: leader) == "living.speaker")
        try await eventually { await service.commands == [.setMedia("kitchen.speaker", .leader("kitchen.speaker"))] }
    }

    @MainActor
    @Test func `the only speaker in a group stays`() async throws {
        let (store, service) = try await demoStore()
        let gym = try #require(store.house?.speakers.first { $0.id == "gym.speaker" })
        #expect(store.toggle(gym, inGroupOf: gym) == "gym.speaker")
        try await Task.sleep(for: .milliseconds(20))
        #expect(await service.commands.isEmpty)
    }

    @MainActor
    @Test func `everywhere adds only the speakers that answer and aren't in yet`() async throws {
        let (store, service) = try await demoStore()
        store.playEverywhere(from: try #require(store.house?.mainLeader))
        try await eventually { await service.commands == [.setMedia("gym.speaker", .leader("kitchen.speaker"))] }
        #expect(store.house?.speakers.first { $0.id == "gym.speaker" }?.leader == "kitchen.speaker")
    }

    @MainActor
    private func demoStore() async throws -> (HouseStore, StubHouseService) {
        let service = StubHouseService(.confirms)
        let store = HouseStore(service: service)
        Task { await store.run() }
        try await eventually { store.status == .live }
        return (store, service)
    }

    private func song(duration: Double, at time: String) -> EntityState {
        EntityState(state: "playing", attributes: [
            "media_duration": .number(duration), "media_position": .number(60),
            "media_position_updated_at": .string(time),
        ])
    }

    @Test @MainActor func `a group gets louder together and stays in balance`() async throws {
        let store = try await HouseStore.live(DemoHouseService())
        store.setVolume(ofGroup: try #require(store.house?.mainLeader), to: 0.35)
        try await eventually {
            let volumes = store.house?.speakers.map { (($0.volume ?? 0) * 100).rounded() }
            // Kitchen and Living Room play together, and the Gym is on its own.
            return volumes?.prefix(3) == [35, 40, 20]
        }
    }

    @Test func `moving within a song names the second to go to`() {
        let command = HouseCommand.seek("media_player.gym", to: 95.4).serviceCall
        #expect(command["service"] == "media_seek")
        #expect(command["service_data"] == .object(["seek_position": .number(95)]))
        #expect(command["target"] == .object(["entity_id": .strings(["media_player.gym"])]))
    }

    @Test @MainActor func `a song goes on from where it was moved to`() async throws {
        let store = try await HouseStore.live(DemoHouseService())
        store.seek(try #require(store.house?.mainLeader), to: 120)
        try await eventually { store.house?.mainLeader?.progress?.position == 120 }
        #expect(store.house?.mainLeader?.progress?.duration == 245)
    }
}
