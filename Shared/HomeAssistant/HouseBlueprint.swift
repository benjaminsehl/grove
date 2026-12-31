import Foundation

/// Turns Home Assistant's long list of entities into the rooms and lights a person would name.
///
/// Home Assistant often lists one lamp several times: on its own, in a light group and in a Hue room.
/// The blueprint keeps one entry for each, and leaves out anything that must not be switched. A group stands
/// in for its lights, unless it covers a whole room: every room already has an "All lights" switch.
struct HouseBlueprint: Sendable {
    /// Lights whose id has one of these words are never shown, so the app can never switch them.
    /// Power relays feed smart downlights and have to stay on. The others are lights on gadgets.
    /// A light group with one of them in it isn't shown either, only its other lights.
    static let hiddenWords: Set<Substring> = ["relay", "indicator", "purifier"]
    /// Wall switches count as lights when a word in their name ends like this, or when they are named after
    /// their room, as in "Bathroom switch".
    static let lightWords = ["light", "lamp", "sconce", "pendant", "chandelier"]
    /// A group whose name ends in one of these words, such as "Kitchen All", covers a whole room.
    static let wholeRoomWords: Set<String> = ["all", "room"]
    /// Scripts that people think of as scenes.
    static let sceneScripts = Set(EverydayScene.allCases.flatMap(\.ids).filter { $0.hasPrefix("script.") })
    private static let leaveHome = "script.leave_home"

    private let floors: [Floor]
    private let scenes: [HouseScene]
    private let climate: [Climate]
    private let appliances: [ApplianceBlueprint]
    private let car: CarBlueprint?
    private let players: [MediaPlayer]
    private let doors: [Door]
    private let alarm: Alarm.ID?
    let cameras: [Camera]
    private let projector: ProjectorBlueprint?
    private let fans: [FanBlueprint]
    /// What knows when the sun sets, the script that starts a film, and the switches of Adaptive Lighting, which changes the
    /// white of a room's lights.
    private let others: [String]
    /// Where the forecast comes from.
    let weather: String?
    /// The people whose phones are followed.
    let people: [String]
    /// The sensors indoors that see whether someone is in a room. Ones that only notice movement miss people who sit still.
    let presenceSensors: [String]
    /// Whether Apple Home says when everyone is out.
    let hasEveryoneOutSwitch: Bool
    /// The script for when everyone leaves, which heating plans listen for.
    let leaveScript: String?

    init(registry: Registry, states: [String: EntityState]) {
        let devices = Dictionary(registry.devices.map { ($0.id, $0) }) { first, _ in first }
        let visible = registry.entities.filter {
            $0.hidden_by == nil && $0.entity_category == nil && states[$0.entity_id] != nil && !CarBlueprint.owns($0)
        }
        func area(of entity: Registry.Entity) -> String? {
            entity.area_id ?? entity.device_id.flatMap { devices[$0]?.area_id }
        }
        func name(of entity: Registry.Entity) -> String {
            let device = entity.device_id.flatMap { devices[$0] }
            let deviceName = device?.name_by_user ?? device?.name
            // Some fans are only called "Fan", and their device says which one.
            if entity.domain == "fan", entity.ownName == "Fan", let deviceName { return deviceName }
            if let camera = Camera.name(of: entity, on: device) { return camera }
            return entity.ownName ?? deviceName ?? states[entity.entity_id]?.friendlyName ?? entity.entity_id
        }

        let areaNames = Dictionary(registry.areas.map { ($0.area_id, $0.name) }) { first, _ in first }
        let candidates = visible.filter { entity in
            guard let room = area(of: entity).flatMap({ areaNames[$0] }) else { return false }
            return states[entity.entity_id]?.isHueRoom == false
                && Self.isLight(entity, named: name(of: entity), in: room)
        }
        let lights = Dictionary(grouping: Self.withoutRepeats(candidates, named: name, states: states), by: area)
        let scenes = Dictionary(grouping: Self.scenes(among: visible), by: area)

        let fans = Dictionary(grouping: visible.filter { $0.domain == "fan" }, by: area).mapValues { fans in
            fans.map { FanBlueprint($0, named: name, in: registry, states: states) }
        }

        func rooms(on floor: String?) -> [Room] {
            registry.areas.filter { $0.floor_id == floor }.compactMap { area in
                let room = Room(
                    id: area.area_id,
                    name: area.name,
                    lights: (lights[area.area_id] ?? []).map {
                        Light(
                            id: $0.entity_id,
                            name: Self.shorten(name(of: $0), in: area.name),
                            isDimmable: false,
                            state: .unreachable
                        )
                    },
                    scenes: (scenes[area.area_id] ?? []).map {
                        HouseScene(id: $0.entity_id, name: Self.shorten(name(of: $0), in: area.name))
                    },
                    fans: (fans[area.area_id] ?? []).map {
                        Fan(id: $0.fan.id, name: Self.shorten($0.fan.name, in: area.name))
                    }
                )
                return room.lights.isEmpty && room.scenes.isEmpty && room.fans.isEmpty ? nil : room
            }
        }

        // From the top of the house down. Outside comes last, though Home Assistant gives it a level among the others.
        func height(_ floor: Registry.Floor) -> Int { floor.name == "Outside" ? .min : floor.level ?? .min + 1 }
        let named = registry.floors
            .sorted { height($0) > height($1) }
            .map { Floor(id: $0.floor_id, name: $0.name, rooms: rooms(on: $0.floor_id)) }
        // Rooms on no floor are usually the yard, unless there is an Outside floor already.
        let hasOutside = named.contains { $0.name == "Outside" }
        let other = Floor(id: "other", name: hasOutside ? "Other" : "Outside", rooms: rooms(on: nil))
        floors = (named + [other]).filter { !$0.rooms.isEmpty }
        self.fans = fans.values.flatMap(\.self)
        climate = Self.climate(among: visible, named: name, in: area, states: states)
        weather = visible.first { $0.domain == "weather" }?.entity_id
        others = (["sun.sun", MovieScript.homeAssistantID] + registry.areas.map { Self.automaticWhite(in: $0.area_id) }).filter { states[$0] != nil }
        people = visible.filter { $0.domain == "person" }.map(\.entity_id)
        hasEveryoneOutSwitch = states[PlanPresence.everyoneOutSwitch] != nil
        leaveScript = states[Self.leaveHome] == nil ? nil : Self.leaveHome
        presenceSensors = Self.presenceSensors(among: visible, in: area, registry: registry, states: states)
        players = Self.players(among: visible, of: registry, named: name, in: area, states: states)
        appliances = registry.entities.filter { states[$0.entity_id] != nil }.compactMap { ApplianceBlueprint($0, in: registry) }
        car = CarBlueprint(in: registry)
        doors = visible.filter { $0.domain == "lock" }.map { Door(id: $0.entity_id, name: name(of: $0), state: .unreachable) }
        alarm = visible.first { $0.entity_id == Alarm.panelID }?.entity_id
        cameras = Camera.all(among: visible, named: name, in: area, registry: registry, states: states)
        projector = ProjectorBlueprint(among: visible)
        self.scenes = (scenes[nil] ?? []).map { HouseScene(id: $0.entity_id, name: name(of: $0)) }
    }

    /// Every scene, without the older ones that another took over from.
    private static func scenes(among entities: [Registry.Entity]) -> [Registry.Entity] {
        let ids = Set(entities.map(\.entity_id))
        let replaced = Set(EverydayScene.allCases.flatMap { $0.ids.filter(ids.contains).dropFirst() })
        return entities.filter {
            ($0.domain == "scene" || sceneScripts.contains($0.entity_id)) && !replaced.contains($0.entity_id)
        }
    }

    private static func automaticWhite(in area: String) -> String { "switch.adaptive_lighting_\(area)" }

    /// By Apple Home if it says so, and otherwise by the phones.
    private func isEveryoneOut(in states: [String: EntityState]) -> Bool? {
        let phones = people.compactMap { states[$0] }.filter(\.isReachable)
        if hasEveryoneOutSwitch, let out = states[PlanPresence.everyoneOutSwitch], out.isReachable {
            // A phone that came home later wins, in case Apple Home missed it.
            let left = out.lastChanged.map { $0 + 300 } ?? .distantPast
            return out.state == "on" && !phones.contains { $0.state == "home" && $0.lastChanged.map { $0 > left } ?? false }
        }
        // Only phones that report can say that someone is out.
        return phones.isEmpty ? nil : arePhonesOut(in: states)
    }

    private func arePhonesOut(in states: [String: EntityState]) -> Bool {
        !people.isEmpty && people.allSatisfy { states[$0].map { $0.isReachable && $0.state != "home" } ?? false }
    }

    private static func presenceSensors(
        among visible: [Registry.Entity], in area: (Registry.Entity) -> String?, registry: Registry,
        states: [String: EntityState]
    ) -> [String] {
        let yard = Set(registry.floors.filter { $0.name == "Outside" }.map(\.floor_id))
        let outside = Set(registry.areas.filter { $0.floor_id.map(yard.contains) ?? false }.map(\.area_id))
        return visible.filter { entity in
            let kind = states[entity.entity_id]?.attributes["device_class"]?.string
            return entity.domain == "binary_sensor" && ["occupancy", "presence"].contains(kind)
                && !(area(entity).map(outside.contains) ?? false)
        }.map(\.entity_id)
    }

    /// The heaters, each with the automation that changes it.
    private static func climate(
        among visible: [Registry.Entity], named name: (Registry.Entity) -> String,
        in area: (Registry.Entity) -> String?, states: [String: EntityState]
    ) -> [Climate] {
        visible.filter { $0.domain == "climate" }.compactMap { entity in
            var climate = Climate(entity, named: name(entity), state: states[entity.entity_id])
            climate.schedule = schedule(for: climate, in: visible, states: states)
            climate.room = area(entity)
            // The Gym Fan reports its heating side as climate, but that belongs to the fan.
            return climate.kind == .fan ? nil : climate
        }
    }

    /// The speakers and TVs, each with what else it needs: a TV's starter, a streamer's or console's remote.
    private static func players(
        among visible: [Registry.Entity], of registry: Registry, named name: (Registry.Entity) -> String,
        in area: (Registry.Entity) -> String?, states: [String: EntityState]
    ) -> [MediaPlayer] {
        // Often hidden, as it looks like a second TV. An old one that no longer answers can still be listed as well.
        let starters = registry.entities.filter { MediaPlayer.isStarter($0) && states[$0.entity_id] != nil }
            .sorted { states[$0.entity_id]?.isReachable == true && states[$1.entity_id]?.isReachable != true }
        let remotes = Dictionary(visible.filter { $0.domain == "remote" }.compactMap { remote in
            remote.device_id.map { ($0, remote.entity_id) }
        }) { first, _ in first }
        let known = Set(states.keys)
        return visible.compactMap {
            var player = MediaPlayer($0, named: name($0), state: states[$0.entity_id])
            if player?.kind == .tv {
                let tv = $0
                let starter = starters.first { name($0).lowercased() == name(tv).lowercased() || $0.device_id != nil && $0.device_id == tv.device_id }?.entity_id
                player?.starter = starter
                player?.artSwitch = MediaPlayer.artSwitch(of: $0.entity_id, startedBy: starter, among: known)
                player?.appSensor = MediaPlayer.appSensor(of: $0.entity_id, startedBy: starter, among: known)
            }
            if player?.system != nil { player?.remote = $0.device_id.flatMap { remotes[$0] } }
            player?.room = area($0)
            return player
        }
    }

    var lightIDs: [String] {
        floors.flatMap(\.rooms).flatMap(\.lights).map(\.id)
    }

    /// Everything the app follows.
    var entityIDs: [String] {
        // One by one, because the compiler gives up on one long sum.
        var ids = lightIDs + (scenes + floors.flatMap(\.rooms).flatMap(\.scenes)).map(\.id)
        ids += climate.map(\.id) + climate.compactMap(\.schedule?.id)
        ids += players.map(\.id) + players.compactMap(\.artSwitch) + players.compactMap(\.appSensor)
        ids += doors.map(\.id) + cameras.flatMap(\.entityIDs) + (projector?.entityIDs ?? [])
        if let alarm { ids += [alarm] + Alarm.helperIDs }
        if let weather { ids.append(weather) }
        ids += others + people + presenceSensors
        if hasEveryoneOutSwitch { ids.append(PlanPresence.everyoneOutSwitch) }
        return ids + fans.flatMap(\.entityIDs) + appliances.flatMap(\.entityIDs) + (car?.entityIDs ?? [])
    }

    func house(from states: [String: EntityState]) -> House {
        var house = House(floors: floors, scenes: scenes.map { $0.reading(states[$0.id]) })
        let fans = Dictionary(uniqueKeysWithValues: fans.map { ($0.fan.id, $0) })
        for floor in house.floors.indices {
            for room in house.floors[floor].rooms.indices {
                house.floors[floor].rooms[room].lights = floors[floor].rooms[room].lights.map { light in
                    let entity = states[light.id]
                    return Light(
                        id: light.id,
                        name: light.name,
                        isDimmable: entity?.isDimmable ?? false,
                        state: entity?.lightState ?? .unreachable,
                        colors: entity.map(LightColor.available) ?? [],
                        color: entity.flatMap(LightColor.init(shownBy:)),
                        hue: entity.flatMap(LightHue.init(shownBy:))
                    )
                }
                let white = states[Self.automaticWhite(in: floors[floor].rooms[room].id)]
                house.floors[floor].rooms[room].hasAutomaticWhite = white.map { $0.state == "on" }
                house.floors[floor].rooms[room].fans = floors[floor].rooms[room].fans.map { fan in
                    fans[fan.id]?.fan(named: fan.name, from: states) ?? fan
                }
                house.floors[floor].rooms[room].scenes = floors[floor].rooms[room].scenes.map { $0.reading(states[$0.id]) }
            }
        }
        house.climate = climate.map { climate in
            guard let entity = states[climate.id] else { return climate }
            var climate = climate.reading(entity)
            // Unless its state is known, there is nothing to show or switch.
            climate.schedule = climate.schedule.flatMap { schedule in
                guard let state = states[schedule.id], state.isReachable else { return nil }
                return HeatingSchedule(id: schedule.id, isRunning: state.state == "on", askingSince: state.runningSince)
            }
            return climate
        }
        house.outdoors = weather.flatMap { states[$0] }.map(Outdoors.init)
        house.sunrise = states["sun.sun"]?.attributes["next_rising"]?.string.flatMap(Date.init(homeAssistantText:))
        house.sunset = states["sun.sun"]?.attributes["next_setting"]?.string.flatMap(Date.init(homeAssistantText:))
        house.isEveryoneOut = isEveryoneOut(in: states)
        house.areParentsOut = arePhonesOut(in: states)
        house.isSomeoneSeen = presenceSensors.isEmpty ? nil : presenceSensors.contains { states[$0]?.state == "on" }
        house.appliances = appliances.map { $0.appliance(from: states) }
        house.car = car?.car(from: states)
        house.players = players.map { player in
            let art = player.artSwitch.flatMap { states[$0] }
            let app = player.appSensor.flatMap { states[$0] }
            return states[player.id].map { player.reading($0, showingArt: art, app: app) } ?? player
        }
        house.doors = doors.map { $0.reading(states[$0.id]) }
        house.alarm = alarm.map { Alarm(id: $0, in: states) }
        house.cameras = cameras.map { $0.reading(states) }
        house.projector = projector?.projector(from: states)
        house.movieScript = MovieScript(in: states)
        return house
    }

    /// The automation this app wrote for a heater, or else one named after a thermostat, such as
    /// `automation.den_thermostat_evening_schedule`.
    private static func schedule(
        for climate: Climate, in entities: [Registry.Entity], states: [String: EntityState]
    ) -> HeatingSchedule? {
        let own = entities.first {
            $0.domain == "automation" && states[$0.entity_id]?.attributes["id"]?.string == PlanAutomation.id(for: climate.id)
        }
        if let own { return HeatingSchedule(id: own.entity_id, isRunning: false) }
        guard climate.kind == .thermostat, let name = climate.id.split(separator: ".").last else { return nil }
        let automation = entities.first {
            $0.domain == "automation" && $0.entity_id.hasPrefix("automation.\(name)_") && $0.entity_id.hasSuffix("_schedule")
        }
        return automation.map { HeatingSchedule(id: $0.entity_id, isRunning: false) }
    }

    private static func isLight(_ entity: Registry.Entity, named name: String, in room: String) -> Bool {
        guard !isHidden(entity.entity_id) else { return false }
        return switch entity.domain {
        case "light": true
        case "switch":
            words(in: name).contains { word in
                lightWords.contains { word.hasSuffix($0) || word.hasSuffix($0 + "s") }
            } || name.lowercased().hasSuffix("\(room) switch".lowercased())
        default: false
        }
    }

    private static func isHidden(_ id: String) -> Bool {
        !hiddenWords.isDisjoint(with: id.split { $0 == "." || $0 == "_" })
    }

    /// Whether switching this entity would switch something hidden, in this group or in a group inside it.
    private static func reachesHidden(_ id: String, states: [String: EntityState], within groups: Set<String> = []) -> Bool {
        guard !groups.contains(id) else { return false }
        return isHidden(id) || (states[id]?.members ?? []).contains {
            reachesHidden($0, states: states, within: groups.union([id]))
        }
    }

    /// Keeps one entry for each real light: the biggest group it is in, short of the whole room, or itself.
    private static func withoutRepeats(
        _ lights: [Registry.Entity], named name: (Registry.Entity) -> String, states: [String: EntityState]
    ) -> [Registry.Entity] {
        func members(of light: Registry.Entity) -> Set<String> { Set(states[light.entity_id]?.members ?? []) }

        let usable = lights.filter { light in
            guard !reachesHidden(light.entity_id, states: states) else { return false }
            // An offline group doesn't say which lights it has, so it could only repeat them.
            guard !members(of: light).isEmpty else { return light.platform != "group" }
            return !wholeRoomWords.contains(words(in: name(light)).last ?? "")
        }
        let groups = usable.map(members)
        return usable.filter { light in
            let own = members(of: light)
            return !groups.contains { $0.contains(light.entity_id) || (!own.isEmpty && own.isStrictSubset(of: $0)) }
        }
    }

    private static func words(in name: String) -> [String] {
        name.lowercased().split { !$0.isLetter }.map(String.init)
    }

    /// "Kitchen Island Pendants" is just "Island Pendants" when you are looking at the Kitchen.
    /// A name can have a curly apostrophe where its room has a straight one.
    private static func shorten(_ name: String, in room: String) -> String {
        guard name.count > room.count + 1, straight(name).hasPrefix(straight(room) + " ") else { return name }
        return String(name.dropFirst(room.count + 1))
    }

    private static func straight(_ name: String) -> String {
        name.replacing("’", with: "'")
    }
}
