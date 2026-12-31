extension HomeAssistantSocket.Command {
    func adding(code: String) -> Self {
        merging(["service_data": .object(["code": .string(code)])]) { $1 }
    }
}

extension HouseCommand {
    /// A scene that Home Assistant keeps only until it restarts. It is never listed among the real ones.
    private static let lightsBefore = "grove_lights_before"

    /// The command as a Home Assistant `call_service` message. It always names exact entities, never
    /// a whole area, so it can't reach a power relay that shares the room.
    var serviceCall: HomeAssistantSocket.Command {
        switch self {
        case .turnOn(let ids): Self.call("homeassistant", "turn_on", ids)
        case .turnOff(let ids): Self.call("homeassistant", "turn_off", ids)
        case .light(let settings):
            // One call for all of them, so a room comes on together.
            Self.call("scene", "apply", data: ["entities": .object(settings.mapValues { .object($0.homeAssistantState) })])
        case .setMode(let id, let setting):
            Self.call("climate", "set_hvac_mode", [id], data: ["hvac_mode": .string(setting.mode.homeAssistantName)])
        case .setTemperature(let id, let setting):
            Self.call("climate", "set_temperature", [id], data: setting.homeAssistantTemperatures)
        case .setSchedule(let id, let isRunning): Self.call("automation", isRunning ? "turn_on" : "turn_off", [id])
        case .setMedia(let id, let change): Self.mediaCall(id, change)
        case .start(_, let starter): Self.call("media_player", "turn_on", [starter])
        case .leaveArt(_, let art): Self.call("switch", "turn_off", [art])
        case .showArt(_, let art): Self.call("switch", "turn_on", [art])
        case .next(let id): Self.call("media_player", "media_next_track", [id])
        case .previous(let id): Self.call("media_player", "media_previous_track", [id])
        case .seek(let id, let second):
            // Sonos only goes to whole seconds.
            Self.call("media_player", "media_seek", [id], data: ["seek_position": .number(second.rounded())])
        case .play(let music, let id):
            // The title comes back as the playlist's name, which is how the app knows a favorite is playing.
            Self.call("media_player", "play_media", [id], data: [
                "media_content_type": "music", "media_content_id": .string(music.uri),
                "enqueue": "replace", "extra": .object(["title": .string(music.title)]),
            ])
        case .open(let app, let id): Self.call("media_player", "select_source", [id], data: ["source": .string(app)])
        case .openApp(let address, let id, let other):
            // A Samsung can take the usual way of opening an app and do nothing. Its second entry also knows one that works.
            Self.call("media_player", "play_media", [other ?? id], data: [
                "media_content_type": "app", "media_content_id": .string(other == nil ? address : "\(address)@run_app_rest"),
            ])
        case .togglePlaying(let id): Self.call("media_player", "media_play_pause", [id])
        case .stepVolume(let id, let isLouder): Self.call("media_player", isLouder ? "volume_up" : "volume_down", [id])
        case .launch(let game, let id):
            Self.call("media_player", "play_media", [id], data: [
                "media_content_type": "game", "media_content_id": .string(game.id),
            ])
        case .shuffle(let id, let isOn): Self.call("media_player", "shuffle_set", [id], data: ["shuffle": .bool(isOn)])
        case .press(let button, let remote, let system):
            Self.call("remote", "send_command", [remote], data: ["command": .string(button.homeAssistantName(on: system))])
        case .setProjector(let id, let isOn): Self.call("remote", isOn ? "turn_on" : "turn_off", [id])
        case .lock(let id): Self.call("lock", "lock", [id])
        case .unlock(let id): Self.call("lock", "unlock", [id])
        case .arm(let id): Self.call("alarm_control_panel", "alarm_arm_away", [id])
        case .disarm(let id): Self.call("alarm_control_panel", "alarm_disarm", [id])
        case .setAlarmLights(let id, let isOn): Self.call("input_boolean", isOn ? "turn_on" : "turn_off", [id])
        case .setFan(let id, let change): Self.fanCall(id, change)
        case .setCar(_, let change, let entity): Self.carCall(entity, change)
        case .readCar(let entity): Self.call("homeassistant", "update_entity", [entity])
        case .run(let id): Self.call("homeassistant", "turn_on", [id])
        case .stopScript(let id): Self.call("script", "turn_off", [id])
        case .rememberLights(let ids):
            Self.call("scene", "create", data: ["scene_id": .string(Self.lightsBefore), "snapshot_entities": .strings(ids)])
        case .restoreLights: Self.call("scene", "turn_on", ["scene.\(Self.lightsBefore)"])
        case .forgetLights: Self.call("scene", "delete", ["scene.\(Self.lightsBefore)"])
        case .dim(let ids, let brightness):
            Self.call("light", "turn_on", ids, data: ["brightness_pct": .number((brightness * 100).rounded())])
        case .setColor(let id, let color): Self.call("light", "turn_on", [id], data: color.serviceData)
        }
    }

    private static func mediaCall(_ id: MediaPlayer.ID, _ change: MediaChange) -> HomeAssistantSocket.Command {
        switch change {
        case .playing(let isPlaying): call("media_player", isPlaying ? "media_play" : "media_pause", [id])
        case .power(let isOn): call("media_player", isOn ? "turn_on" : "turn_off", [id])
        case .volume(let volume): call("media_player", "volume_set", [id], data: ["volume_level": .number(volume)])
        case .source(let source): call("media_player", "select_source", [id], data: ["source": .string(source)])
        case .leader(let leader) where leader == id: call("media_player", "unjoin", [id])
        case .leader(let leader): call("media_player", "join", [leader], data: ["group_members": .strings([id])])
        }
    }

    private static func carCall(_ id: String, _ change: CarChange) -> HomeAssistantSocket.Command {
        switch change {
        case .locked(let isLocked): call("lock", isLocked ? "lock" : "unlock", [id])
        case .climate(let isOn): call("climate", isOn ? "turn_on" : "turn_off", [id])
        case .temperature(let degrees): call("climate", "set_temperature", [id], data: ["temperature": .number(degrees)])
        case .defrost(let isOn), .charging(let isOn), .sentry(let isOn): call("switch", isOn ? "turn_on" : "turn_off", [id])
        case .limit(let limit): call("number", "set_value", [id], data: ["value": .number((limit * 100).rounded())])
        case .trunk(let isOpen), .windows(let isOpen): call("cover", isOpen ? "open_cover" : "close_cover", [id])
        case .openFrunk: call("cover", "open_cover", [id])
        case .flash, .honk: call("button", "press", [id])
        }
    }

    /// A speed and a preset go along with turning on, because some fans ignore them while they are off.
    /// Home Assistant rounds a speed up to the next one the fan has, so a third has to be sent as 33, and two as 66.
    private static func fanCall(_ id: Fan.ID, _ change: FanChange) -> HomeAssistantSocket.Command {
        switch change {
        case .power(let isOn): call("fan", isOn ? "turn_on" : "turn_off", [id])
        case .speed(let speed): call("fan", "turn_on", [id], data: ["percentage": .number((speed * 100).rounded(.down))])
        case .preset(let preset): call("fan", "turn_on", [id], data: ["preset_mode": .string(preset)])
        }
    }

    private static func call(
        _ domain: String, _ service: String, _ ids: [String] = [], data: [String: JSONValue] = [:]
    ) -> HomeAssistantSocket.Command {
        let target: HomeAssistantSocket.Command = ids.isEmpty ? [:] : ["target": .object(["entity_id": .strings(ids)])]
        return [
            "type": "call_service",
            "domain": .string(domain),
            "service": .string(service),
            "service_data": .object(data),
        ].merging(target) { $1 }
    }
}
