import CoreGraphics
import Testing
@testable import Home

/// The TVs outside the theatre, and every screen's apps, remote and volume.
@MainActor
struct ScreenTests {
    private let tvOn: [String: DeviceState] = ["living.tv": .media(.power(true))]

    @Test func `a TV that is on comes on show, unless music plays`() {
        var house = House.demo.setting(tvOn)
        #expect(house.player(onShow: nil)?.id == "kitchen.speaker")
        #expect(house.choices(besides: house.speakers[0]).map(\.id) == ["living.tv", "kitchen.speaker"])
        #expect(house.player(onShow: "living.tv")?.id == "living.tv")
        house = house.setting(["kitchen.speaker": .media(.playing(false)), "living.speaker": .media(.playing(false))])
        #expect(house.player(onShow: nil)?.id == "living.tv")
        #expect(house.groupName(of: house.screens[0]) == "Living Room")
    }

    @Test func `an Apple TV without a film is on show while the receiver is on for it`() {
        let browsing = House.demo.setting(["theatre.streamer": .media(.power(true)), "theatre.receiver": .media(.source("Apple TV"))])
        #expect(browsing.watching?.id == "theatre.streamer")
        #expect(House.demo.setting(["theatre.streamer": .media(.power(true))]).watching == nil)
    }

    @Test func `a film left paused can go on, but not while it is on show`() {
        #expect(House.demo.pausedFilm?.title == "A Trip to the Moon")
        #expect(House.demo.setting(["theatre.receiver": .media(.source("Apple TV"))]).pausedFilm == nil)
    }

    @Test func `every screen offers the apps it can open`() throws {
        let house = House.demo
        #expect(house.filmScreens.map(\.id) == ["theatre.streamer", "living.tv", "gym.tv"])
        #expect(house.gameScreens.map(\.id) == ["theatre.console", "living.tv"])
        var streamer = try #require(house.theatre?.streamer)
        #expect(ScreenApp.films(on: streamer) == [.netflix, .primeVideo, .appleTV, .youTube, .disney, .plex, .infuse])
        #expect(ScreenApp.appleTV.name(on: streamer) == "TV")
        streamer.sources = []
        #expect(ScreenApp.films(on: streamer) == [.netflix, .primeVideo, .appleTV, .youTube, .disney])
        #expect(ScreenApp.films(on: house.screens[1]) == [.netflix, .primeVideo, .appleTV, .youTube, .disney])
    }

    @Test func `the app that is open is known by its name or its package`() {
        #expect(ScreenApp(running: "TV") == .appleTV)
        #expect(ScreenApp(running: "disney+") == .disney)
        #expect(ScreenApp(running: "com.netflix.ninja") == .netflix)
        #expect(ScreenApp(running: "Settings") == nil)
    }

    @Test func `opening an app turns the TV on first`() async throws {
        let service = StubHouseService(.confirms)
        let store = try await liveStore(service)
        store.open(.netflix, on: try #require(store.house?.screens.first))
        #expect(store.startingScreen?.id == "living.tv")
        try await eventually { store.startingScreen == nil }
        #expect(await service.commands == [.setMedia("living.tv", .power(true)), .openApp(at: "3201907018807", on: "living.tv")])
        let tv = try #require(store.house?.screens.first)
        #expect(store.app(on: tv) == .netflix)
        store.turnOff(tv)
        #expect(store.app(on: tv) == nil)
        try await eventually { await service.commands.last == .setMedia("living.tv", .power(false)) }
    }

    /// A TV like the one in the living room: turned on through a second entry, and with a painting to leave first.
    private func artTV(_ change: (inout MediaPlayer) -> Void) throws -> House {
        var house = House.demo
        let index = try #require(house.players.firstIndex { $0.id == "living.tv" })
        house.players[index].starter = "living.tv_2"
        house.players[index].artSwitch = "living.art"
        change(&house.players[index])
        return house
    }

    @Test func `a TV that shows a painting leaves it before it opens an app`() async throws {
        let service = StubHouseService(.confirms, house: try artTV { $0.isShowingArt = true })
        let store = try await liveStore(service)
        store.open(.netflix, on: try #require(store.house?.screens.first))
        try await eventually { store.startingScreen == nil }
        #expect(await service.commands == [
            .leaveArt("living.tv", through: "living.art"), .openApp(at: "3201907018807", on: "living.tv", through: "living.tv_2"),
        ])
    }

    @Test func `power closes the app of a TV with paintings, once, and then leaves its painting`() async throws {
        let service = StubHouseService(.confirms, house: try artTV {
            $0.state = .playing
            $0.isInApp = true
        })
        let store = try await liveStore(service)
        let tv = try #require(store.house?.screens.first)
        store.togglePower(tv)
        store.togglePower(tv)
        try await eventually { store.starting.leaving == nil }
        #expect(await service.commands == [.setMedia("living.tv", .power(false))])
        await service.report { house in
            for index in house.players.indices where house.players[index].id == "living.tv" { house.players[index].isShowingArt = true }
        }
        try await eventually { store.house?.screens.first?.isShowingArt == true }
        store.togglePower(try #require(store.house?.screens.first))
        try await eventually { await service.commands.last == .leaveArt("living.tv", through: "living.art") }
        #expect(await service.commands.count == 2)
    }

    /// This TV can close its app and still answer with an error, and its app sensor is some seconds behind.
    @Test(arguments: [true, false])
    func `a TV is asked once while its app is open, and only an app that stays open is an error`(closes: Bool) async throws {
        let service = StubHouseService(.fails, house: try artTV {
            $0.state = .playing
            $0.source = "Disney+"
            $0.isInApp = true
        })
        let store = try await liveStore(service, responseTimeout: .milliseconds(200))
        store.togglePower(try #require(store.house?.screens.first))
        try await eventually { await service.commands.count == 1 }
        // Its main entry says off, and on again, before the sensor lets go of the app.
        for state in [MediaPlayer.State.off, .playing] {
            await service.report { house in
                for index in house.players.indices where house.players[index].id == "living.tv" {
                    house.players[index].state = state
                    house.players[index].isInApp = state != .off
                }
            }
            try await eventually { store.house?.screens.first?.isInApp == (state != .off) }
            #expect(store.starting.leaving == "living.tv")
            store.togglePower(try #require(store.house?.screens.first))
        }
        if closes {
            await service.report { house in
                for index in house.players.indices where house.players[index].id == "living.tv" {
                    house.players[index].source = nil
                    house.players[index].isInApp = false
                    house.players[index].isShowingArt = true
                }
            }
        }
        try await eventually { store.starting.leaving == nil }
        #expect(store.notice == (closes ? nil : "Living Room TV didn’t turn off"))
        #expect(await service.commands == [.setMedia("living.tv", .power(false))])
    }

    /// Asked to turn off while it shows its painting, it would really turn off.
    @Test func `a TV that has no app open after all is never turned off`() async throws {
        let service = StubHouseService(.confirms, house: try artTV { $0.state = .playing })
        let store = try await liveStore(service)
        var stale = try #require(store.house?.screens.first)
        stale.isInApp = true
        store.turnOff(stale)
        try await eventually { store.starting.leaving == nil }
        #expect(await service.commands == [.showArt("living.tv", through: "living.art")])
    }

    @Test(arguments: [true, false])
    func `power brings back a TV that is really off, or says that it didn't`(comesOn: Bool) async throws {
        let service = StubHouseService(.ignores, house: try artTV { _ in })
        let store = try await liveStore(service)
        store.togglePower(try #require(store.house?.screens.first))
        try await eventually { await service.commands == [.start("living.tv", through: "living.tv_2")] }
        if comesOn {
            await service.report { house in
                for index in house.players.indices where house.players[index].id == "living.tv" { house.players[index].isShowingArt = true }
            }
        }
        try await eventually { store.startingScreen == nil }
        #expect(store.notice == (comesOn ? nil : "Living Room TV didn’t turn on"))
        #expect(await service.commands.count == (comesOn ? 1 : 2))
    }

    @Test(arguments: [true, false])
    func `an app is on its way until the TV shows it, or it says that it didn't open`(opens: Bool) async throws {
        let service = StubHouseService(.confirms, house: try artTV { $0.state = .idle; $0.appSensor = "living.app" })
        let store = try await liveStore(service)
        store.open(.disney, on: try #require(store.house?.screens.first))
        try await eventually { await service.commands.count == 1 }
        #expect(store.startingScreen?.id == "living.tv")
        if opens {
            await service.report { house in
                for index in house.players.indices where house.players[index].id == "living.tv" { house.players[index].source = "Disney+" }
            }
        }
        try await eventually { store.startingScreen == nil }
        #expect(store.notice == (opens ? nil : "Disney+ didn’t open"))
    }

    @Test func `the volume buttons move the rooms that play music`() async throws {
        let service = StubHouseService(.confirms)
        let store = try await liveStore(service)
        let kitchen = try #require(store.house?.speakers.first)
        store.stepVolume(onShow: kitchen, isLouder: true)
        try await eventually { await !service.commands.isEmpty }
        #expect(try #require(store.house?.speakers.first?.volume) > (kitchen.volume ?? 1))
    }

    @Test func `one remote goes by what is on, then by what was used last, once for each room`() {
        let house = House.demo
        #expect(house.remoteScreens().map(\.room) == ["theatre", "living", "gym"])
        #expect(house.remoteScreens(besides: house.theatre?.console).first?.id == "theatre.console")
        #expect(house.remoteScreen(shown: nil, last: "")?.id == "theatre.streamer")
        #expect(house.remoteScreen(shown: "kitchen.speaker", last: "gym.tv")?.id == "gym.tv")
        #expect(house.setting(tvOn).remoteScreen(shown: nil, last: "gym.tv")?.id == "living.tv")
    }

    @Test func `a TV that never says it is on still gets asked for the app`() async throws {
        let service = StubHouseService(.ignores)
        let store = HouseStore(service: service, responseTimeout: .milliseconds(20))
        Task { await store.run() }
        try await eventually { store.status == .live }
        store.open(.youTube, on: try #require(store.house?.screens.last))
        try await eventually { store.starting.tv == nil }
        #expect(await service.commands.last == .openApp(at: "https://www.youtube.com", on: "gym.tv"))
        // The app stops believing it is on a moment after it gave up waiting. It may well be on, so its remote works.
        try await eventually { store.house?.screens.last?.isOn == false }
        let tv = try #require(store.house?.screens.last)
        #expect(!tv.isOn && store.takesButtons(tv))
    }

    @Test func `a paused film goes on once the projector shows it`() async throws {
        var house = House.demo
        house.projector = Projector(id: "projector", state: .off)
        let service = StubHouseService(.confirms, house: house)
        let store = try await liveStore(service)
        store.start(.paused, in: try #require(store.house?.theatre))
        try await eventually { store.starting.scene == nil }
        let commands = await service.commands
        #expect(commands.last == .setMedia("theatre.streamer", .playing(true)))
        #expect(commands.contains(.setProjector("projector", isOn: true)))
        #expect(commands.contains(.setMedia("theatre.receiver", .source("Apple TV"))))
    }

    @Test func `volume goes in steps, to the receiver for the theatre and through the TV elsewhere`() async throws {
        let service = StubHouseService(.confirms, house: House.demo.setting(["gym.tv": .media(.power(true))]))
        let store = try await liveStore(service)
        store.stepVolume(of: try #require(store.house?.theatre?.streamer), isLouder: true)
        try await eventually { await service.commands.count == 1 }
        store.stepVolume(of: try #require(store.house?.screens.last), isLouder: false)
        try await eventually { await service.commands.count == 2 }
        #expect(await service.commands == [.setMedia("theatre.receiver", .volume(0.4 + 0.02)), .stepVolume("gym.tv", isLouder: false)])
    }

    @Test(arguments: [
        (MediaPlayer.System.appleTV, ["up", "select", "menu", "home"]), (.xbox, ["Up", "A", "B", "Nexus"]),
        (.samsung, ["KEY_UP", "KEY_ENTER", "KEY_RETURN", "KEY_HOME"]), (.android, ["DPAD_UP", "DPAD_CENTER", "BACK", "HOME"]),
    ])
    func `each remote has its own words`(system: MediaPlayer.System, words: [String]) {
        #expect([RemoteButton.up, .select, .back, .home].map { $0.homeAssistantName(on: system) } == words)
    }

    @Test func `a Google TV is found with its remote, and only steps its volume`() throws {
        let entities = ["media_player.gym", "remote.gym"].map {
            Registry.Entity(
                entity_id: $0, name: "Gym TV", original_name: nil, device_id: "gym", area_id: nil, hidden_by: nil,
                entity_category: nil, platform: "androidtv_remote"
            )
        }
        let states = [
            "media_player.gym": EntityState(state: "on", attributes: ["device_class": "tv", "app_name": "com.netflix.ninja", "supported_features": .number(1024 + 128)]),
            "remote.gym": EntityState(state: "on", attributes: [:]),
        ]
        let blueprint = HouseBlueprint(registry: Registry(floors: [], areas: [], devices: [], entities: entities), states: states)
        let tv = try #require(blueprint.house(from: states).screens.first)
        #expect(tv.system == .android)
        #expect(tv.remote == "remote.gym")
        #expect(!tv.canSetVolume)
        #expect(tv.source == "com.netflix.ninja")
    }

    @Test func `opening an app and stepping the volume become calls`() {
        let open = HouseCommand.openApp(at: "netflix://", on: "media_player.gym").serviceCall
        #expect(open["service"] == "play_media")
        #expect(open["service_data"] == .object(["media_content_type": "app", "media_content_id": "netflix://"]))
        let other = HouseCommand.openApp(at: "3201907018807", on: "media_player.tv", through: "media_player.tv_2").serviceCall
        #expect(other["target"] == .object(["entity_id": .strings(["media_player.tv_2"])]))
        #expect(other["service_data"] == .object(["media_content_type": "app", "media_content_id": "3201907018807@run_app_rest"]))
        let art = HouseCommand.leaveArt("media_player.tv", through: "switch.tv_art_mode").serviceCall
        #expect(art["domain"] == "switch" && art["service"] == "turn_off")
        #expect(HouseCommand.showArt("media_player.tv", through: "switch.tv_art_mode").serviceCall["service"] == "turn_on")
        #expect(HouseCommand.stepVolume("media_player.gym", isLouder: true).serviceCall["service"] == "volume_up")
        #expect(HouseCommand.togglePlaying("media_player.gym").serviceCall["service"] == "media_play_pause")
    }

    @Test func `a swipe presses once per stretch, and a tap by where it lands`() {
        let size = CGSize(width: 300, height: 300)
        var swipe = TouchSteps(at: CGPoint(x: 100, y: 100))
        #expect(swipe.move(to: CGPoint(x: 130, y: 100)) == nil)
        #expect(swipe.move(to: CGPoint(x: 150, y: 110)) == .right)
        #expect(swipe.move(to: CGPoint(x: 155, y: 160)) == .down)
        #expect(swipe.end(at: CGPoint(x: 155, y: 160), in: size) == nil)
        let tap = TouchSteps(at: .zero)
        #expect(tap.end(at: CGPoint(x: 150, y: 170), in: size) == .select)
        #expect(tap.end(at: CGPoint(x: 10, y: 140), in: size) == .left)
        #expect(tap.end(at: CGPoint(x: 150, y: 290), in: size) == .down)
    }

    private func liveStore(_ service: StubHouseService, responseTimeout: Duration = .milliseconds(50)) async throws -> HouseStore {
        let store = HouseStore(service: service, responseTimeout: responseTimeout)
        Task { await store.run() }
        try await eventually { store.status == .live }
        return store
    }
}
