import Foundation
import Testing
@testable import Home

/// One tap on an app or a game, from a dark theatre to it being open.
@MainActor
struct TheatrePickTests {
    private let off: [String: DeviceState] = [
        "theatre.receiver": .media(.power(false)), "theatre.streamer": .media(.power(false)),
    ]
    private let game = Game(id: "ABC123", name: "Night Ridge")

    @Test func `a game wakes the Xbox, chooses its input and starts`() async throws {
        let service = StubHouseService(.confirms, house: House.demo.setting(off))
        let store = try await liveStore(service)
        store.start(.game(game), in: try #require(store.house?.theatre))
        #expect(store.starting.pick == .game(game))
        try await eventually { store.starting.scene == nil }
        #expect(store.starting.pick == nil)
        let commands = await service.commands
        #expect(commands.contains(.setMedia("theatre.console", .power(true))))
        #expect(!commands.contains(.setMedia("theatre.streamer", .power(true))))
        #expect(commands.suffix(2) == [.setMedia("theatre.receiver", .source("Xbox")), .launch(game, on: "theatre.console")])
    }

    @Test func `an app opens on the Apple TV and leaves the Xbox asleep`() async throws {
        let service = StubHouseService(.confirms, house: House.demo.setting(off))
        let store = try await liveStore(service)
        store.start(.app("Netflix"), in: try #require(store.house?.theatre))
        try await eventually { store.starting.scene == nil }
        let commands = await service.commands
        #expect(commands.last == .open(app: "Netflix", on: "theatre.streamer"))
        #expect(commands.contains(.setMedia("theatre.receiver", .source("Apple TV"))))
        #expect(!commands.contains(.setMedia("theatre.console", .power(true))))
    }

    @Test func `the next app leaves the lights as they are`() async throws {
        let on = off.merging(["theatre.receiver": .media(.source("Apple TV")), "theatre.streamer": .media(.power(true))]) { $1 }
        let house = House.demo.setting(on).setting(["theatre.receiver": .media(.power(true))])
        let service = StubHouseService(.confirms, house: house)
        let store = try await liveStore(service)
        store.start(.app("Plex"), in: try #require(store.house?.theatre))
        try await eventually { store.starting.scene == nil }
        let commands = await service.commands
        #expect(commands.last == .open(app: "Plex", on: "theatre.streamer"))
        #expect(!commands.contains { if case .dim = $0 { true } else { false } })
    }

    @Test func `an Xbox that stays asleep is said so, and no game is sent`() async throws {
        let service = StubHouseService(.ignores, house: House.demo.setting(off))
        let store = HouseStore(service: service, responseTimeout: .milliseconds(20))
        Task { await store.run() }
        try await eventually { store.status == .live }
        store.start(.game(game), in: try #require(store.house?.theatre))
        try await eventually { store.starting.scene == nil }
        #expect(store.notice == "Theatre Xbox didn’t wake up")
        #expect(await !service.commands.contains(.launch(game, on: "theatre.console")))
    }

    @Test func `turning the theatre off turns off an Xbox that is on`() throws {
        let house = House.demo.setting(["theatre.console": .media(.power(true))])
        #expect(try #require(house.theatre).stopCommands.contains(.setMedia("theatre.console", .power(false))))
        #expect(!house.screens.contains { $0.kind == .console })
    }

    @Test func `installed games come with their covers, and start by their id`() throws {
        let answer = Data("""
        {"title": "Games", "media_content_id": "Game", "can_play": false, "children": [
            {"title": "Night Ridge", "media_content_id": "ABC123", "can_play": true, "thumbnail": "https://example.com/a.png"},
            {"title": "Emerald", "media_content_id": "DEF456", "can_play": true, "thumbnail": null}
        ]}
        """.utf8)
        let games = try JSONDecoder().decode(InstalledGames.self, from: answer).games
        #expect(games == [
            Game(id: "ABC123", name: "Night Ridge", cover: URL(string: "https://example.com/a.png")),
            Game(id: "DEF456", name: "Emerald"),
        ])
        let call = HouseCommand.launch(games[0], on: "media_player.games").serviceCall
        #expect(call["service"] == "play_media")
        #expect(call["service_data"] == .object(["media_content_type": "game", "media_content_id": "ABC123"]))
    }

    @Test func `the shelf lists the games of a console that is off`() async throws {
        let shelf = MediaShelf(service: DemoHouseService())
        await shelf.loadGames(on: "theatre.console")
        #expect(shelf.games.map(\.name) == ["Night Ridge", "Rally Days", "Emerald", "Tiny Farm"])
    }

    private func liveStore(_ service: StubHouseService) async throws -> HouseStore {
        let store = HouseStore(service: service, responseTimeout: .milliseconds(50))
        Task { await store.run() }
        try await eventually { store.status == .live }
        return store
    }
}
