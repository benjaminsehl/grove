import Foundation
import Testing
@testable import Home

/// What the Lock Screen and the Dynamic Island get to show.
struct PlayingCardTests {
    private let film: [String: DeviceState] = [
        "theatre.receiver": .media(.source("Apple TV")), "theatre.streamer": .media(.playing(true)),
    ]

    @Test func `a song comes with its rooms, which stay in balance`() throws {
        var card = try #require(PlayingCard(.demo))
        #expect(!card.isFilm)
        #expect(card.place == "Kitchen and Living Room")
        #expect(card.levels.map(\.id) == ["kitchen.speaker", "living.speaker"])
        card.setVolume(to: 0.35)
        #expect(card.levels.map { ($0.volume * 100).rounded() } == [35, 40])
    }

    @Test func `a film has the receiver's volume`() throws {
        let card = try #require(PlayingCard(House.demo.setting(film)))
        #expect(card.isFilm)
        #expect(card.place == "Theatre")
        #expect(card.levels == [PlayingCard.Level(id: "theatre.receiver", volume: 0.4)])
    }

    @Test func `a game or a quiet house has no card`() {
        var game = House.demo.setting(["theatre.console": .media(.power(true)), "theatre.receiver": .media(.source("Xbox"))])
        #expect(PlayingCard(game) == nil)
        game.players = []
        #expect(PlayingCard(game) == nil)
    }

    @Test func `pausing stops the time where it is`() throws {
        var house = House.demo
        house.players[0].progress = SongProgress(duration: 200, position: 10, reported: .now - 30)
        var card = try #require(PlayingCard(house))
        card.expect(.setMedia(card.player.id, .playing(false)))
        #expect(card.player.state == .paused)
        #expect(abs((card.player.progress?.position ?? 0) - 40) < 1)
        card.expect(.seek(card.player.id, to: 120))
        #expect(card.player.progress?.position == 120)
    }

    @Test func `it survives the way to the extension`() throws {
        let card = try #require(PlayingCard(House.demo.setting(film)))
        #expect(try JSONDecoder().decode(PlayingCard.self, from: JSONEncoder().encode(card)) == card)
    }

    @Test func `the extension tries the address from anywhere first`() throws {
        let server = try #require(Server(address: "http://10.0.0.2:8123", awayAddress: "https://house.example.com", token: "x")).awayFirst
        #expect(server.url.host() == "house.example.com")
        let cover = try #require(URL(string: "http://10.0.0.2:8123/api/cover?token=1"))
        #expect(server.reachable(cover).absoluteString == "https://house.example.com/api/cover?token=1")
        let elsewhere = try #require(URL(string: "https://covers.example.org/a.jpg"))
        #expect(server.reachable(elsewhere) == elsewhere)
    }
}
