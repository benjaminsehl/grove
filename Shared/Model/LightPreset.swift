/// How bright each layer of a room's light is at one time of day, from 0 for off to 1.
struct LightPreset: Sendable {
    /// What a light is for. Light from lamps and walls is softer than light from the ceiling, so it stays on longest.
    enum Layer {
        case ceiling, glow, task

        init(_ light: Light) {
            func has(_ words: [String]) -> Bool { words.contains { light.name.localizedCaseInsensitiveContains($0) } }
            self = has(["lamp", "sconce", "night light", "accent", "cabinet", "shelf", "twinkle", "lantern"]) ? .glow
                : has(["task", "counter", "desk"]) ? .task : .ceiling
        }
    }

    /// What people do in a room.
    enum Use {
        case living, work, outdoors

        init(_ room: Room) {
            func has(_ words: [String]) -> Bool { words.contains { room.name.localizedCaseInsensitiveContains($0) } }
            self = has(["yard", "porch", "deck", "patio", "driveway"]) ? .outdoors
                : has(["office", "gym", "craft", "scullery", "laundry", "mudroom", "storage", "furnace", "garage"]) ? .work
                : .living
        }
    }

    var ceiling, glow, task: Double

    /// For a room that has nothing softer at night. Enough to walk by.
    static let faintest = 0.03

    init(_ use: Use, at time: TimeOfDay) {
        (ceiling, glow, task) = switch (use, time) {
        case (.living, .morning): (0.5, 0.5, 0.7)
        case (.living, .day): (0.8, 0.7, 1)
        case (.living, .evening): (0.3, 0.3, 0.5)
        case (.living, .late): (0.12, 0.15, 0.2)
        case (.living, .night): (0, 0.03, 0)
        case (.work, .morning): (0.8, 0.8, 0.8)
        case (.work, .day): (1, 1, 1)
        case (.work, .evening): (0.6, 0.5, 0.8)
        case (.work, .late): (0.3, 0.3, 0.3)
        case (.work, .night): (0.1, 0.1, 0.1)
        case (.outdoors, .morning), (.outdoors, .evening): (0.6, 0.6, 0.6)
        case (.outdoors, .day): (1, 1, 1)
        case (.outdoors, .late): (0.4, 0.4, 0.4)
        case (.outdoors, .night): (0.25, 0.25, 0.25)
        }
    }

    func level(of light: Light) -> Double {
        switch Layer(light) {
        case .ceiling: ceiling
        case .glow: glow
        case .task: task
        }
    }
}

extension Room {
    /// Named after a child, as in "Sam's Room", or shared by them. The parents' one is just the Bedroom.
    var isForChildren: Bool {
        let name = name.lowercased().replacing("’", with: "'")
        return name.hasSuffix("'s room") || name.hasPrefix("kids")
    }

    /// How to turn on some of this room's lights. Late in the day, lights that can't dim stay off if others can do the job.
    func settings(for lights: [Light], at time: TimeOfDay) -> [Light.ID: LightSetting] {
        let lights = lights.filter { $0.state != .unreachable }
        let dimmers = lights.filter(\.isDimmable)
        let preset = LightPreset(LightPreset.Use(self), at: time)
        let hasSoftLight = dimmers.contains { preset.level(of: $0) > 0 }
        let canChooseWhite = hasAutomaticWhite != true
        let isDark = time == .late || time == .night
        return Dictionary(uniqueKeysWithValues: lights.compactMap { light in
            guard light.isDimmable else { return isDark && !dimmers.isEmpty ? nil : (light.id, LightSetting()) }
            let level = hasSoftLight ? preset.level(of: light) : LightPreset.faintest
            guard level > 0 else { return nil }
            return (light.id, LightSetting(level: level, color: canChooseWhite && light.colors.contains(time.color) ? time.color : nil))
        })
    }
}
