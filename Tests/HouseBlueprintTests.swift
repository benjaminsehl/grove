import Foundation
import Testing
@testable import Home

struct HouseBlueprintTests {
    let blueprint = HouseBlueprint(registry: Fixtures.registry, states: Fixtures.states)
    var house: House { blueprint.house(from: Fixtures.states) }

    @Test func `each real light appears once, in its room`() {
        #expect(blueprint.lightIDs.sorted() == [
            "light.deck", "light.den", "light.den_lamp", "light.studio_downlights", "light.studio_sconces",
            "light.yard", "switch.bath", "switch.loft_lights",
        ])
        #expect(house.room("den")?.lights.map(\.id) == ["light.den", "light.den_lamp"])
    }

    @Test func `a switch named after its room is that room's light, and other switches are not`() {
        #expect(house.room("bath")?.lights.map(\.id) == ["switch.bath"])
    }

    @Test func `groups for a whole room or part of a bigger group are left out`() {
        #expect(house.room("studio")?.lights.map(\.id) == ["light.studio_sconces", "light.studio_downlights"])
    }

    @Test func `power relays can never be switched`() {
        #expect(!blueprint.lightIDs.contains("light.den_power_relay"))
    }

    /// The garage opener has no sensor yet, so what it says about the door can be wrong.
    @Test func `a garage door is never followed, whatever it says`() {
        let garage = Registry(
            floors: [], areas: [.init(area_id: "garage", name: "Garage", floor_id: nil)], devices: [],
            entities: [Fixtures.entity("cover.garage", name: "Garage Door", area: "garage")]
        )
        let blueprint = HouseBlueprint(
            registry: garage, states: ["cover.garage": EntityState(state: "open", attributes: ["device_class": "garage"])]
        )
        #expect(!blueprint.entityIDs.contains("cover.garage"))
        #expect(blueprint.house(from: [:]).rooms.isEmpty)
    }

    @Test func `floors run from the top down, then the ones without a level, then rooms without a floor`() {
        #expect(house.floors.map(\.name) == ["Top", "Ground", "Outside", "Other"])
        #expect(house.room("empty") == nil)
    }

    @Test func `outside comes after the basement, whatever its level`() {
        let floors = [("outside", "Outside", 0), ("low", "Basement", -1), ("main", "Main", 0)]
        let registry = Registry(
            floors: floors.map { .init(floor_id: $0.0, name: $0.1, level: $0.2) },
            areas: floors.map { .init(area_id: "\($0.0)_area", name: "\($0.1) Area", floor_id: $0.0) },
            devices: [],
            entities: floors.map { Fixtures.entity("light.\($0.0)", name: "Lamp", area: "\($0.0)_area") }
        )
        let states = Dictionary(uniqueKeysWithValues: floors.compactMap { floor in
            Fixtures.states["light.yard"].map { ("light.\(floor.0)", $0) }
        })
        let house = HouseBlueprint(registry: registry, states: states).house(from: states)
        #expect(house.floors.map(\.name) == ["Main", "Basement", "Outside"])
    }

    @Test func `names drop the room they are in and fall back to the device`() {
        #expect(house.room("den")?.lights.map(\.name) == ["Downlights", "Lamp"])
        #expect(house.room("loft")?.lights.map(\.name) == ["Main Lights"])
    }

    @Test func `an empty name, as Lutron lights have, counts as none`() throws {
        let json = """
        [{"entity_id": "light.hall_main", "name": "", "original_name": "", "device_id": "dimmer"},
         {"entity_id": "switch.hall_lights", "name": null, "original_name": "", "device_id": "switch"}]
        """
        let registry = Registry(
            floors: [.init(floor_id: "ground", name: "Ground", level: 0)],
            areas: [.init(area_id: "hall", name: "Hall", floor_id: "ground")],
            devices: [
                .init(id: "dimmer", name: "Hall Pendants", name_by_user: nil, area_id: "hall"),
                .init(id: "switch", name: "Hall Main Lights", name_by_user: nil, area_id: "hall"),
            ],
            entities: try JSONDecoder().decode([Registry.Entity].self, from: Data(json.utf8))
        )
        let states = ["light.hall_main": Fixtures.light("on"), "switch.hall_lights": Fixtures.light("off")]
        let house = HouseBlueprint(registry: registry, states: states).house(from: states)
        #expect(house.room("hall")?.lights.map(\.name) == ["Pendants", "Main Lights"])
    }

    @Test func `states and brightness come through, and offline lights say so`() {
        #expect(house.room("den")?.lights.map(\.state) == [.on(brightness: 0.2), .unreachable])
        #expect(house.room("yard")?.lights.map(\.state) == [.off])
        #expect(house.room("loft")?.lights.map(\.isDimmable) == [false])
    }

    @Test func `scenes go to their room or to the whole house`() {
        #expect(house.scenes.map(\.name) == ["Bedtime", "Leave Home"])
        #expect(house.room("den")?.scenes.map(\.name) == ["Movie"])
    }

    @Test func `Apple Home's word on who is out beats a phone that never says it left`() {
        let left = Date(timeIntervalSince1970: 1000)
        let registry = Registry(floors: [], areas: [], devices: [], entities: [Fixtures.entity("person.a", name: "A")])
        func isEveryoneOut(_ out: String?, phoneSince phone: Date) -> Bool? {
            var states = ["person.a": EntityState(state: "home", attributes: [:], lastChanged: phone)]
            states[PlanPresence.everyoneOutSwitch] = out.map { EntityState(state: $0, attributes: [:], lastChanged: left) }
            return HouseBlueprint(registry: registry, states: states).house(from: states).isEveryoneOut
        }
        #expect(isEveryoneOut(nil, phoneSince: left - 60) == false)
        #expect(isEveryoneOut("on", phoneSince: left - 60) == true)
        #expect(isEveryoneOut("on", phoneSince: left + 600) == false)
        #expect(isEveryoneOut("off", phoneSince: left - 60) == false)
    }

    @Test(arguments: [("not_home", true), ("Work", true), ("home", false), ("unknown", false)])
    func `both parents are out when neither phone is home, whoever else is`(second: String, areOut: Bool) {
        let people = ["person.a", "person.b"].map { Fixtures.entity($0, name: $0) }
        let states = [
            "person.a": EntityState(state: "not_home", attributes: [:]), "person.b": EntityState(state: second, attributes: [:]),
            PlanPresence.everyoneOutSwitch: EntityState(state: "off", attributes: [:]),
        ]
        let house = HouseBlueprint(registry: Registry(floors: [], areas: [], devices: [], entities: people), states: states).house(from: states)
        #expect(house.areParentsOut == areOut)
        #expect(house.isEveryoneOut == false)
    }

    @Test func `sensors indoors say whether someone is seen`() throws {
        let areas = [("den", "Ground"), ("yard", "Outside")]
        let registry = Registry(
            floors: areas.map { .init(floor_id: $0.1, name: $0.1, level: 0) },
            areas: areas.map { .init(area_id: $0.0, name: $0.0, floor_id: $0.1) }, devices: [],
            entities: areas.map { Fixtures.entity("binary_sensor.\($0.0)", name: "Presence", area: $0.0) }
        )
        func states(_ den: String) -> [String: EntityState] {
            let sensor: [String: JSONValue] = ["device_class": "occupancy"]
            return [
                "binary_sensor.den": EntityState(state: den, attributes: sensor),
                "binary_sensor.yard": EntityState(state: "on", attributes: sensor),
            ]
        }
        let blueprint = HouseBlueprint(registry: registry, states: states("off"))
        #expect(blueprint.presenceSensors == ["binary_sensor.den"])
        #expect(blueprint.house(from: states("off")).isSomeoneSeen == false)
        #expect(blueprint.house(from: states("on")).isSomeoneSeen == true)
        #expect(house.isSomeoneSeen == nil)
    }

    @Test func `an automation that is still busy says since when`() {
        var state = EntityState(state: "on", attributes: ["current": .number(1), "last_triggered": .string("2026-01-31T18:30:00+00:00")])
        #expect(state.runningSince == Date(timeIntervalSince1970: 1_769_884_200))
        state.attributes["current"] = .number(0)
        #expect(state.runningSince == nil)
    }

    @Test func `heaters come through with their settings, and a fan is not one`() {
        #expect(house.climate == [
            Climate(
                id: "climate.main", name: "Den", kind: .thermostat, range: 4.5...37, current: 22,
                activity: .cooling,
                setting: ClimateSetting(mode: .auto, warmTo: 21, coolTo: 26),
                schedule: HeatingSchedule(id: "automation.main_evening_schedule", isRunning: true),
                room: "den"
            ),
            Climate(
                id: "climate.bath_floor", name: "Bath", kind: .floor, range: 10...32, step: 1,
                setting: ClimateSetting(mode: .off, warmTo: 28), room: "bath"
            ),
            Climate(id: "climate.studio", name: "Studio", kind: .baseboard, room: "studio"),
        ])
    }

    @Test func `auto sends both temperatures, and the other modes send one`() {
        #expect(ClimateSetting(mode: .auto, warmTo: 20, coolTo: 25).homeAssistantTemperatures
            == ["target_temp_low": .number(20), "target_temp_high": .number(25)])
        #expect(ClimateSetting(mode: .heat, warmTo: 20, coolTo: 25).homeAssistantTemperatures
            == ["temperature": .number(20)])
        #expect(ClimateSetting(mode: .cool, warmTo: 20, coolTo: 25).homeAssistantTemperatures
            == ["temperature": .number(25)])
    }

    @Test func `a door that is still locking is not shown as locked`() {
        #expect(house.doors == [Door(id: "lock.shed", name: "Shed Door", state: .unlocked)])
        #expect(Door.State(EntityState(state: "locked", attributes: [:])) == .locked)
        #expect(Door.State(EntityState(state: "unavailable", attributes: [:])) == .unreachable)
        #expect(Door.State(nil) == .unreachable)
    }

    @Test func `each speaker and TV appears once, with its group and what it can do`() {
        #expect(house.players == [
            MediaPlayer(
                id: "media_player.den", name: "Den", kind: .speaker, state: .paused, volume: 0.3,
                title: "Song", artist: "Band", artwork: URL(string: "/api/cover/den?token=t&cache=1"),
                leader: "media_player.loft", canTurnOn: false, room: "den"
            ),
            MediaPlayer(
                id: "media_player.loft", name: "Loft", kind: .speaker, leader: "media_player.loft", canTurnOn: false,
                room: "loft"
            ),
            MediaPlayer(
                id: "media_player.tv", name: "Den TV", kind: .tv, system: .samsung, state: .idle, volume: 0.1, starter: "media_player.tv_2",
                room: "den"
            ),
            MediaPlayer(
                id: "media_player.films", name: "Films Apple TV", kind: .streamer, system: .appleTV, state: .off,
                remote: "remote.films", room: "studio"
            ),
            MediaPlayer(
                id: "media_player.games", name: "Games Xbox", kind: .console, system: .xbox, state: .off,
                remote: "remote.games", room: "studio"
            ),
        ])
    }

    @Test(arguments: ["Line-in", "TV"], ["playing", "paused"])
    func `the sound of a computer or a TV isn't music`(source: String, state: String) {
        let office = MediaPlayer(id: "media_player.office", name: "Office", kind: .speaker)
        let input = office.reading(EntityState(state: state, attributes: [
            "source": .string(source), "media_title": .string(source), "volume_level": .number(0.3),
        ]))
        #expect(input.state == .idle && !input.hasSong && input.volume == 0.3)
        var house = House(floors: [], scenes: [])
        house.players = [input]
        #expect(PlayingCard(house) == nil)
        let song = office.reading(EntityState(state: state, attributes: ["source": "Spotify Connect", "media_title": "Song"]))
        #expect(song.title == "Song" && song.state != .idle)
    }

    @Test(arguments: [("on", nil, false), ("off", nil, true), ("unavailable", nil, false), ("unavailable", "Film", true)])
    func `a TV that only shows a painting isn't on`(art: String, title: String?, isOn: Bool) {
        let tv = MediaPlayer(id: "media_player.tv", name: "TV", kind: .tv, artSwitch: "switch.tv_art_mode")
        let entity = EntityState(state: "on", attributes: title.map { ["media_title": .string($0)] } ?? [:])
        #expect(tv.reading(entity, showingArt: EntityState(state: art, attributes: [:])).isOn == isOn)
        #expect(tv.reading(entity, showingArt: EntityState(state: art, attributes: [:])).isShowingArt == (art == "on"))
    }

    @Test func `a TV with an app open is on, whatever its art switch says`() {
        let entities = [Fixtures.entity("media_player.tv", name: "TV", platform: "samsungtv")]
        func tv(_ state: String, app: String) -> MediaPlayer? {
            let states = [
                "media_player.tv": EntityState(state: state, attributes: ["device_class": "tv"]),
                "switch.tv_art_mode": EntityState(state: "on", attributes: [:]), "sensor.tv_app": EntityState(state: app, attributes: [:]),
            ]
            let blueprint = HouseBlueprint(registry: Registry(floors: [], areas: [], devices: [], entities: entities), states: states)
            #expect(blueprint.entityIDs.contains("sensor.tv_app"))
            return blueprint.house(from: states).players.first
        }
        let watching = tv("on", app: "Disney+")
        #expect(watching?.isOn == true && watching?.isShowingArt == false && watching?.source == "Disney+")
        #expect(watching?.source.flatMap(ScreenApp.init(running:)) == .disney)
        #expect(tv("on", app: "none")?.isShowingArt == true && tv("on", app: "unavailable")?.isOn == false)
        #expect(watching?.isInApp == true && tv("on", app: "none")?.isInApp == false && tv("on", app: "unavailable")?.isInApp == false)
        #expect(tv("on", app: "Gallery")?.isShowingArt == true)
        #expect(tv("off", app: "Disney+")?.isOn == false)
        #expect(tv("off", app: "Disney+")?.isInApp == false)
    }

    @Test func `a TV finds its second entry when that is hidden, and not one that is gone`() {
        func entity(_ id: String, _ platform: String, hidden: String? = nil) -> Registry.Entity {
            Registry.Entity(
                entity_id: id, name: "TV", original_name: nil, device_id: nil, area_id: nil, hidden_by: hidden,
                entity_category: nil, platform: platform
            )
        }
        let entities = [
            entity("media_player.old", "samsungtv_smart"), entity("media_player.tv", "samsungtv"),
            entity("media_player.tv_2", "samsungtv_smart", hidden: "user"),
        ]
        let states = [
            "media_player.old": EntityState(state: "unavailable", attributes: [:]),
            "media_player.tv": EntityState(state: "off", attributes: ["device_class": "tv"]),
            "media_player.tv_2": EntityState(state: "off", attributes: ["device_class": "tv"]),
            "switch.tv_art_mode": EntityState(state: "on", attributes: [:]),
        ]
        let house = HouseBlueprint(registry: Registry(floors: [], areas: [], devices: [], entities: entities), states: states).house(from: states)
        #expect(house.players.map(\.id) == ["media_player.tv"])
        #expect(house.players.first?.starter == "media_player.tv_2")
        #expect(house.players.first?.canTurnOn == true)
        // The switch can lag behind a TV that is off.
        #expect(house.players.first?.isShowingArt == false)
    }

    @Test func `a TV's art switch is found by its name or that of its second entry`() {
        let known: Set = ["switch.tv_art_mode", "switch.den"]
        #expect(MediaPlayer.artSwitch(of: "media_player.tv", startedBy: nil, among: known) == "switch.tv_art_mode")
        #expect(MediaPlayer.artSwitch(of: "media_player.tv_2", startedBy: "media_player.tv", among: known) == "switch.tv_art_mode")
        #expect(MediaPlayer.artSwitch(of: "media_player.den", startedBy: nil, among: known) == nil)
    }

    @Test func `a TV can be turned on through its second entry, and is off only when its own entry says so`() {
        let command = HouseCommand.start("tv", through: "tv_2")
        #expect(command.serviceCall["service"] == "turn_on")
        #expect(command.serviceCall["target"] == .object(["entity_id": .strings(["tv_2"])]))
        #expect(command.expectedStates == ["tv": .media(.power(true))])
    }

    @Test func `joining is asked of the leader, and leaving of the speaker itself`() {
        let join = HouseCommand.setMedia("b", .leader("a")).serviceCall
        #expect(join["service"] == "join")
        #expect(join["target"] == .object(["entity_id": .strings(["a"])]))
        #expect(join["service_data"] == .object(["group_members": .strings(["b"])]))
        let leave = HouseCommand.setMedia("b", .leader("b")).serviceCall
        #expect(leave["service"] == "unjoin")
        #expect(leave["target"] == .object(["entity_id": .strings(["b"])]))
    }

    @Test func `a plan written by the app goes before an older schedule, for any heater`() throws {
        var states = Fixtures.states
        states["automation.main_evening_schedule"]?.attributes["id"] = "someone_elses"
        states["automation.porch_schedule"] = EntityState(state: "off", attributes: ["id": "grove_heating_bath_floor"])
        let house = HouseBlueprint(registry: Fixtures.registry, states: states).house(from: states)
        #expect(house.climate.first { $0.id == "climate.bath_floor" }?.schedule == HeatingSchedule(id: "automation.porch_schedule", isRunning: false))
        #expect(house.climate.first { $0.id == "climate.main" }?.schedule?.id == "automation.main_evening_schedule")
        states["automation.porch_schedule"]?.attributes["id"] = "grove_heating_main"
        let planned = HouseBlueprint(registry: Fixtures.registry, states: states).house(from: states)
        #expect(planned.climate.first { $0.id == "climate.main" }?.schedule?.id == "automation.porch_schedule")
    }
}
