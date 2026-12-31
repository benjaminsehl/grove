import Testing
@testable import Home

/// What comes on show on the Media page when a film or a game is on.
struct WatchingTests {
    private func house(_ changes: (inout [MediaPlayer.ID: MediaPlayer]) -> Void) -> House {
        var house = House.demo
        var players = Dictionary(uniqueKeysWithValues: house.players.map { ($0.id, $0) })
        for id in ["kitchen.speaker", "living.speaker"] { players[id]?.state = .paused }
        players["theatre.receiver"]?.source = "Apple TV"
        changes(&players)
        house.players = house.players.compactMap { players[$0.id] }
        return house
    }

    @Test func `a film that plays wins over a paused song, and over one that plays`() {
        let film = house { $0["theatre.streamer"]?.state = .playing }
        #expect(film.player(onShow: nil)?.id == "theatre.streamer")
        let both = house {
            $0["theatre.streamer"]?.state = .playing
            $0["kitchen.speaker"]?.state = .playing
        }
        #expect(both.player(onShow: nil)?.id == "theatre.streamer")
        #expect(both.player(onShow: "kitchen.speaker")?.id == "kitchen.speaker")
    }

    @Test func `there is always a way from the film to the music`() throws {
        let film = house { $0["theatre.streamer"]?.state = .playing }
        let shown = try #require(film.player(onShow: nil))
        #expect(film.choices(besides: shown).map(\.id) == ["theatre.streamer", "kitchen.speaker"])
        #expect(film.groupName(of: shown) == "Theatre")
    }

    @Test func `a paused film gives way to music that plays`() {
        let paused = house { _ in }
        #expect(paused.player(onShow: nil)?.id == "theatre.streamer")
        let music = house { $0["kitchen.speaker"]?.state = .playing }
        #expect(music.player(onShow: nil)?.id == "kitchen.speaker")
    }

    @Test func `a film left paused doesn't count once the theatre is off or does something else`() {
        #expect(house { $0["theatre.receiver"]?.state = .off }.watching == nil)
        #expect(house { $0["theatre.receiver"]?.source = "Xbox" }.watching == nil)
    }

    @Test func `a game is on show while the receiver is on the Xbox`() {
        let game = house {
            $0["theatre.receiver"]?.source = "Xbox"
            $0["theatre.console"]?.state = .idle
            $0["theatre.console"]?.title = "Night Ridge"
        }
        #expect(game.player(onShow: nil)?.id == "theatre.console")
    }

    @Test func `an app that doesn't say what is on goes by its own name`() {
        var player = MediaPlayer(id: "a", name: "Theatre Apple TV", kind: .streamer, state: .playing)
        #expect(player.pictureTitle == "Theatre Apple TV")
        player.source = "Netflix"
        #expect(player.pictureTitle == "Netflix")
        let netflix = player.reading(EntityState(state: "playing", attributes: ["app_name": "Netflix"]))
        #expect(netflix.source == "Netflix")
    }
}
