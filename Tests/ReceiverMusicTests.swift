import Foundation
import Testing
@testable import Home

@MainActor
struct ReceiverMusicTests {
    /// Notes what it is asked to play.
    private final class Spotify: ReceiverMusic {
        var played: [Music] = []
        var problem: SpotifyProblem?

        func play(_ music: Music, from start: MusicStart?, isShuffled: Bool, on receiver: MediaPlayer) async throws {
            if let problem { throw problem }
            played.append(music)
        }
    }

    private let playlist = Music(uri: "spotify:playlist:abc", title: "Sunday")

    private func store(_ service: StubHouseService, _ spotify: Spotify) async throws -> HouseStore {
        let store = HouseStore(service: service, responseTimeout: .milliseconds(200))
        store.receiverMusic = spotify
        Task { await store.run() }
        try await eventually { store.status == .live }
        return store
    }

    @Test func `a favorite for the theatre wakes the receiver and sets how loud, then Spotify plays`() async throws {
        let service = StubHouseService(.confirms, house: House.demo.setting(["theatre.receiver": .media(.power(false))]))
        let spotify = Spotify()
        let store = try await store(service, spotify)
        store.play(Favorite(name: "Sunday", music: playlist, volumes: ["theatre.receiver": 0.35]))
        try await eventually { spotify.played == [playlist] && store.starting.favorite == nil }
        #expect(await service.commands == [
            .setMedia("theatre.receiver", .power(true)), .setMedia("theatre.receiver", .volume(0.35)),
        ])
    }

    @Test func `the other rooms still get it from Home Assistant`() async throws {
        let service = StubHouseService(.confirms)
        let spotify = Spotify()
        let store = try await store(service, spotify)
        store.play(Favorite(name: "Sunday", music: playlist, volumes: ["gym.speaker": 0.2, "theatre.receiver": 0.3]))
        try await eventually { spotify.played.count == 1 }
        #expect(await service.commands.contains(.play(playlist, on: "gym.speaker")))
        #expect(await !service.commands.contains(.play(playlist, on: "theatre.receiver")))
    }

    @Test func `when Spotify can't play, it says why`() async throws {
        let spotify = Spotify()
        spotify.problem = .unknownReceiver(name: "Home Theater")
        let store = try await store(StubHouseService(.confirms), spotify)
        store.play(Favorite(name: "Sunday", music: playlist, volumes: ["theatre.receiver": 0.3]))
        try await eventually { store.notice?.contains("Home Theater") == true }
        #expect(!store.starting.isReceiverStarting)
    }

    @Test func `the receiver comes on show with music, and not with a film`() throws {
        var house = House.demo
        let index = try #require(house.players.firstIndex { $0.kind == .receiver })
        house.players[index].title = "Apple TV"
        #expect(house.player(onShow: "theatre.receiver")?.id == "kitchen.speaker")
        house.players[index].title = "Demo Song"
        house.players[index].state = .playing
        let receiver = try #require(house.player(onShow: "theatre.receiver"))
        #expect(receiver.id == "theatre.receiver")
        #expect(house.groupName(of: receiver) == "Home Theater")
        #expect(house.player(onShow: nil)?.id == "kitchen.speaker")
        #expect(house.choices(besides: receiver).map(\.id) == ["kitchen.speaker", "theatre.receiver"])
        for speaker in ["kitchen.speaker", "living.speaker"] { house = house.setting([speaker: .media(.playing(false))]) }
        #expect(house.player(onShow: nil)?.id == "theatre.receiver")
        #expect(house.choices(besides: receiver).map(\.id) == ["kitchen.speaker", "theatre.receiver"])
    }

    @Test func `the volume bar moves the receiver`() async throws {
        let service = StubHouseService(.confirms)
        let store = try await store(service, Spotify())
        store.setVolume(ofGroup: try #require(store.house?.reachableReceiver), to: 0.45)
        try await eventually { await service.commands.count == 1 }
        guard case .setMedia("theatre.receiver", .volume(let volume)) = await service.commands[0] else {
            Issue.record("Another command")
            return
        }
        #expect(abs(volume - 0.45) < 0.001)
    }

    @Test func `a playlist comes in at a song, and a song plays by itself`() {
        let start = MusicStart(song: "spotify:track:xyz", second: 12.5)
        let joined = SpotifyPlayback(playlist, from: start)
        #expect(joined.context_uri == playlist.uri && joined.uris == nil)
        #expect(joined.offset?.uri == "spotify:track:xyz" && joined.position_ms == 12_500)
        let song = SpotifyPlayback(Music(uri: "spotify:track:xyz", title: "Song"))
        #expect(song.uris == ["spotify:track:xyz"] && song.context_uri == nil && song.position_ms == nil)
    }

    @Test(arguments: zip(["Home Theater", "Den"], ["named", "avr"]))
    func `the receiver is found by its name, or as the only receiver`(name: String, expected: String) throws {
        let json = """
        {"devices": [
            {"id": "phone", "name": "Phone", "type": "Smartphone", "is_restricted": false},
            {"id": "avr", "name": "Denon", "type": "AVR", "is_restricted": false},
            {"id": "locked", "name": "home theater", "type": "Speaker", "is_restricted": true},
            {"id": "named", "name": "Home theater", "type": "Speaker", "is_restricted": false}
        ]}
        """
        let reply = try JSONDecoder().decode(SpotifyReply.Devices.self, from: Data(json.utf8))
        #expect(reply.receiver(named: name) == expected)
    }

    @Test func `an older sign-in keeps showing the library but may not play`() {
        let tokens = SpotifyTokens(access: "a", refresh: "r", expires: .now, scopes: SpotifyApp.libraryScopes)
        #expect(tokens.covers(SpotifyApp.libraryScopes))
        #expect(!tokens.covers(SpotifyApp.playbackScopes))
        #expect(SpotifyApp.scopes.contains("playlist-read-private"))
    }
}
