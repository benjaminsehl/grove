import Foundation
import Testing
@testable import Home

struct MusicSpaceTests {
    private let music = Music(uri: "spotify:playlist:abc", title: "Slow Evenings")

    @Test func `each space has the speakers of its rooms`() {
        #expect(House.demo.musicSpaces == [.mainFloor, .gym, .office, .wholeHouse])
        #expect(House.demo.speakers(in: .mainFloor).map(\.id) == ["kitchen.speaker", "living.speaker"])
        #expect(House.demo.speakers(in: .gym).map(\.id) == ["gym.speaker"])
        #expect(House.demo.speakers(in: .office).map(\.id) == ["office.speaker"])
        #expect(House.demo.speakers(in: .wholeHouse) == House.demo.speakers)
    }

    @Test func `a space without a speaker isn't there`() {
        var house = House.demo
        house.players.removeAll { $0.id == "gym.speaker" }
        #expect(house.musicSpaces == [.mainFloor, .office, .wholeHouse])
    }

    @Test func `it plays as loud as the rooms are, and only where a speaker answers`() {
        #expect(House.demo.volumes(in: .wholeHouse) == ["kitchen.speaker": 0.25, "living.speaker": 0.3, "gym.speaker": 0.2])
        #expect(House.demo.volumes(in: .office).isEmpty)
    }

    @Test func `a favorite belongs to the smallest space that has its rooms`() {
        #expect(House.demo.space(of: favorite(["kitchen.speaker"])) == .mainFloor)
        #expect(House.demo.space(of: favorite(["gym.speaker"])) == .gym)
        #expect(House.demo.space(of: favorite(["gym.speaker", "kitchen.speaker"])) == .wholeHouse)
        #expect(House.demo.space(of: favorite(["gone.speaker"])) == nil)
    }

    @Test func `settings from before there were spaces still load`() throws {
        let old = Data(#"{"favorites": [], "scenes": []}"#.utf8)
        var settings = try JSONDecoder().decode(MediaSettings.self, from: old)
        #expect(settings.space(.office).tastes == ["Focus", "Electronic", "Hip hop"])
        settings.save(MusicSpace(kind: .office, tastes: ["Jazz"]))
        settings.save(MusicSpace(kind: .office, tastes: ["Piano"]))
        let loaded = try JSONDecoder().decode(MediaSettings.self, from: JSONEncoder().encode(settings))
        #expect(loaded.space(.office).tastes == ["Piano"])
        #expect(loaded.space(.gym) == MusicSpace(.gym))
    }

    @Test func `empty and repeated tastes are left out`() {
        #expect(MusicSpace.tidy([" Focus ", "", "focus", "Hip hop"]) == ["Focus", "Hip hop"])
    }

    @Test func `tastes take turns on the shelf, and nothing is on it twice`() {
        func music(_ name: String) -> Music { Music(uri: "spotify:playlist:\(name)", title: name, detail: "9 songs") }
        let mixed = MusicSpace.mix([
            (taste: "Focus", playlists: [music("a"), music("b"), music("c")]), (taste: "Hip hop", playlists: [music("d"), music("a")]),
        ])
        #expect(mixed.map(\.title) == ["a", "d", "b", "c"])
        #expect(mixed.map(\.detail) == ["Focus", "Hip hop", "Focus", "Focus"])
        #expect(MusicSpace.mix([(taste: "Focus", playlists: [music("a"), music("b")])], limit: 1).count == 1)
        #expect(MusicSpace.mix([]).isEmpty)
    }

    private func favorite(_ rooms: [MediaPlayer.ID]) -> Favorite {
        Favorite(name: "Dinner", music: music, volumes: Dictionary(uniqueKeysWithValues: rooms.map { ($0, 0.3) }))
    }
}
