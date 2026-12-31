import Foundation
@testable import Home

/// A small Home Assistant with the kinds of duplicates and hazards a real one has.
enum Fixtures {
    static let registry = Registry(
        floors: [
            .init(floor_id: "outside", name: "Outside", level: nil),
            .init(floor_id: "ground", name: "Ground", level: 0),
            .init(floor_id: "top", name: "Top", level: 1),
        ],
        areas: [
            .init(area_id: "den", name: "Den", floor_id: "ground"),
            .init(area_id: "loft", name: "Loft", floor_id: "top"),
            .init(area_id: "bath", name: "Bath", floor_id: "top"),
            .init(area_id: "studio", name: "Studio", floor_id: "ground"),
            .init(area_id: "deck", name: "Deck", floor_id: "outside"),
            .init(area_id: "yard", name: "Yard", floor_id: nil),
            .init(area_id: "empty", name: "Empty", floor_id: "ground"),
        ],
        devices: [
            .init(id: "relay", name: "Den Switch", name_by_user: nil, area_id: "den"),
            .init(id: "lamp", name: "Den Lamp", name_by_user: nil, area_id: "den"),
            .init(id: "films", name: "Films Apple TV", name_by_user: nil, area_id: "studio"),
            .init(id: "games", name: "Games Xbox", name_by_user: nil, area_id: "studio"),
            .init(id: "doorbell", name: "Deck Doorbell", name_by_user: nil, area_id: "deck"),
            .init(id: "tower", name: "Loft Fan", name_by_user: nil, area_id: "loft"),
        ],
        entities: [
            entity("light.den_power_relay", name: "Den Power Relay", device: "relay"),
            entity("light.den_1", name: "Den 1"),
            entity("light.den_2", name: "Den 2"),
            entity("light.den", name: "Den Downlights", area: "den"),
            entity("light.den_everything", name: "Den Everything"),
            entity("light.den_lamp", name: nil, device: "lamp"),
            entity("light.den_hue_room", name: "Den", area: "den"),
            entity("switch.loft_lights", name: "Loft Main Lights", area: "loft"),
            entity("switch.loft_fan", name: "Loft Fan", area: "loft"),
            entity("switch.bath", name: "Loft bath switch", area: "bath"),
            entity("switch.bath_heater", name: "Heater switch", area: "bath"),
            entity("switch.studio_adaptive", name: "Adaptive Lighting: Studio", area: "studio"),
            entity("light.studio_1", name: "Studio 1", area: "studio"),
            entity("light.studio_2", name: "Studio 2", area: "studio"),
            entity("light.studio_3", name: "Studio 3", area: "studio"),
            entity("light.studio_sconces", name: "Studio Sconces", area: "studio"),
            entity("light.studio_downlights", name: "Studio Downlights", area: "studio"),
            entity("light.studio_row", name: "Studio Row", area: "studio"),
            entity("light.studio_room", name: "Studio Room", area: "studio"),
            entity("light.studio_all", name: "Studio All", area: "studio"),
            entity("light.studio_offline", name: "Studio Offline Pair", area: "studio", platform: "group"),
            entity("light.deck", name: "Deck Lights", area: "deck"),
            entity("light.loft_hidden", name: "Loft Hidden", area: "loft", hidden: "user"),
            entity("light.yard", name: "Sconces", area: "yard"),
            entity("climate.main", name: "Den Thermostat", area: "den"),
            entity("automation.main_evening_schedule", name: "Evening heat"),
            entity("automation.porch_schedule", name: "Porch lights"),
            entity("lock.shed", name: "Shed Door", area: "den"),
            entity("climate.bath_floor", name: "Bath Floor", area: "bath"),
            entity("climate.studio", name: "Studio Baseboard", area: "studio"),
            entity("climate.loft_fan", name: "Loft Fan", device: "tower"),
            entity("fan.loft_fan", name: "Loft Fan", device: "tower"),
            entity("sensor.loft_fan_pm_2_5", name: "Loft Fan PM 2.5", device: "tower"),
            entity("sensor.loft_fan_filter_life", name: "Loft Fan Filter Life", device: "tower", category: "diagnostic"),
            entity("fan.bath_fan", name: "Bath Fan", area: "bath"),
            entity("fan.den_purifier", name: "Den Purifier Fan", area: "den"),
            entity("media_player.den", name: "Den Speakers", area: "den", platform: "sonos"),
            entity("media_player.loft", name: "Loft", area: "loft", platform: "sonos"),
            entity("media_player.tv", name: "Den TV", area: "den", platform: "samsungtv"),
            entity("media_player.tv_2", name: "Den TV", area: "den", platform: "samsungtv_smart"),
            entity("media_player.tv_cast", name: "Den TV", platform: "cast"),
            entity("media_player.films", name: "Films Apple TV", device: "films", platform: "apple_tv"),
            entity("remote.films", name: nil, device: "films", platform: "apple_tv"),
            entity("media_player.games", name: "Games Xbox", device: "games", platform: "xbox"),
            entity("remote.games", name: nil, device: "games", platform: "xbox"),
            entity("remote.tv", name: "Den TV", area: "den", platform: "samsungtv"),
            entity("camera.den", name: "Den Camera", area: "den"),
            entity("camera.deck_high", name: "High resolution channel", device: "doorbell"),
            entity("scene.bedtime", name: "Bedtime"),
            entity("scene.den_movie", name: "Den Movie", area: "den"),
            entity("script.leave_home", name: "Leave Home"),
            entity("script.den_helper", name: "Den Helper"),
        ]
    )

    /// The bath floor was unreachable for a while.
    static let pastStates: [String: JSONValue] = [
        "climate.bath_floor": .array([
            .object(["s": "heat", "a": .object(["current_temperature": .number(20.5)]), "lu": .number(1000)]),
            .object(["s": "unavailable", "a": .object([:]), "lu": .number(2000.5)]),
            .object(["s": "off", "a": .object(["current_temperature": .number(21)]), "lu": .number(3000), "lc": .number(2500)]),
        ]),
    ]

    static let states: [String: EntityState] = [
        "light.den_power_relay": light("on"),
        "light.den_1": light("on", ["brightness": .number(255)]),
        "light.den_2": light("on", ["brightness": .number(255)]),
        "light.den": light("on", ["brightness": .number(51), "entity_id": .strings(["light.den_1", "light.den_2"])]),
        "light.den_everything": light("on", ["entity_id": .strings(["light.den", "light.den_lamp"])]),
        "light.den_lamp": light("unavailable"),
        "light.den_hue_room": light("on", ["is_hue_group": .bool(true)]),
        "switch.loft_lights": EntityState(state: "off", attributes: [:]),
        "switch.loft_fan": EntityState(state: "on", attributes: [:]),
        "switch.bath": EntityState(state: "on", attributes: [:]),
        "switch.bath_heater": EntityState(state: "on", attributes: [:]),
        "switch.studio_adaptive": EntityState(state: "on", attributes: [:]),
        "light.studio_1": light("off"),
        "light.studio_2": light("off"),
        "light.studio_3": light("off"),
        "light.studio_sconces": light("off"),
        "light.studio_downlights": group("light.studio_1", "light.studio_2", "light.studio_3"),
        "light.studio_row": group("light.studio_1", "light.studio_2"),
        "light.studio_room": group("light.studio_1", "light.studio_2", "light.studio_3", "light.studio_sconces"),
        "light.studio_all": group("light.studio_downlights", "light.studio_sconces"),
        "light.studio_offline": EntityState(state: "unavailable", attributes: [:]),
        "light.deck": light("off"),
        "light.loft_hidden": light("on"),
        "light.yard": light("off", ["brightness": .null]),
        "climate.main": EntityState(state: "heat_cool", attributes: [
            "hvac_modes": .strings(["off", "heat", "cool", "heat_cool"]), "min_temp": .number(4.5),
            "max_temp": .number(37), "current_temperature": .number(22), "temperature": .null,
            "target_temp_low": .number(21), "target_temp_high": .number(26), "hvac_action": "cooling",
        ]),
        "automation.main_evening_schedule": EntityState(state: "on", attributes: [:]),
        "automation.porch_schedule": EntityState(state: "on", attributes: [:]),
        "lock.shed": EntityState(state: "locking", attributes: [:]),
        "climate.bath_floor": EntityState(state: "off", attributes: [
            "temperature": .number(28), "min_temp": .number(10), "max_temp": .number(32), "target_temp_step": .number(1),
        ]),
        "climate.studio": EntityState(state: "unavailable", attributes: [:]),
        "climate.loft_fan": EntityState(state: "cool", attributes: [
            "temperature": .number(10), "current_temperature": .number(21), "min_temp": .number(1), "max_temp": .number(37),
        ]),
        "fan.loft_fan": EntityState(state: "on", attributes: [
            "percentage": .number(60), "percentage_step": .number(10), "supported_features": .number(63),
            "preset_modes": .strings(["Auto", "Normal"]), "preset_mode": "Normal",
        ]),
        "sensor.loft_fan_pm_2_5": EntityState(state: "3", attributes: [:]),
        "sensor.loft_fan_filter_life": EntityState(state: "49", attributes: [:]),
        "fan.bath_fan": EntityState(state: "off", attributes: ["percentage_step": .number(100), "supported_features": .number(48)]),
        "fan.den_purifier": EntityState(state: "unavailable", attributes: [:]),
        "media_player.den": EntityState(state: "paused", attributes: [
            "group_members": .strings(["media_player.loft", "media_player.den"]), "volume_level": .number(0.3),
            "media_title": "Song", "media_artist": "Band", "entity_picture": "/api/cover/den?token=t&cache=1",
            "supported_features": .number(8321599),
        ]),
        "media_player.loft": EntityState(state: "unavailable", attributes: [:]),
        "media_player.tv": EntityState(state: "on", attributes: [
            "device_class": "tv", "volume_level": .number(0.1), "supported_features": .number(24381),
        ]),
        "media_player.tv_2": EntityState(state: "off", attributes: ["device_class": "tv"]),
        "media_player.tv_cast": EntityState(state: "off", attributes: [:]),
        "media_player.films": EntityState(state: "standby", attributes: ["supported_features": .number(384)]),
        "media_player.games": EntityState(state: "off", attributes: ["supported_features": .number(384)]),
        "remote.games": EntityState(state: "on", attributes: [:]),
        "remote.films": EntityState(state: "on", attributes: [:]),
        "remote.tv": EntityState(state: "on", attributes: [:]),
        "camera.den": EntityState(state: "idle", attributes: ["supported_features": .number(2)]),
        "camera.deck_high": EntityState(state: "unavailable", attributes: [:]),
        "scene.bedtime": EntityState(state: "unknown", attributes: [:]),
        "scene.den_movie": EntityState(state: "unknown", attributes: [:]),
        "script.leave_home": EntityState(state: "off", attributes: [:]),
        "script.den_helper": EntityState(state: "off", attributes: [:]),
    ]

    static func light(_ state: String, _ attributes: [String: JSONValue] = [:]) -> EntityState {
        let modes: [String: JSONValue] = ["supported_color_modes": .strings(["brightness"])]
        return EntityState(state: state, attributes: modes.merging(attributes) { $1 })
    }

    private static func group(_ members: String...) -> EntityState {
        light("off", ["entity_id": .strings(members)])
    }

    static func entity(
        _ id: String, name: String?, device: String? = nil, area: String? = nil, hidden: String? = nil,
        platform: String? = nil, category: String? = nil
    ) -> Registry.Entity {
        .init(
            entity_id: id, name: name, original_name: nil, device_id: device,
            area_id: area, hidden_by: hidden, entity_category: category, platform: platform
        )
    }
}
