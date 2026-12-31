import Foundation
import Testing
@testable import Home

struct DeviceRegistryTests {
    /// One TV that two integrations know, two lamps on one bridge, and a sensor that is running low.
    private static let registry = """
    {
      "devices": [
        {"id": "tv1", "name": "Den TV", "area_id": "den", "config_entry_id": "tv"},
        {"id": "tv2", "name": "den tv", "area_id": "den", "config_entry_id": "tv-smart"},
        {"id": "bridge", "name": "Bridge", "config_entry_id": "hue", "entry_type": "service"},
        {"id": "lamp1", "name": "Lamp", "area_id": "den", "config_entry_id": "hue"},
        {"id": "lamp2", "name": "Lamp", "area_id": "den", "config_entry_id": "hue"},
        {"id": "door", "name": "Door", "name_by_user": "Back Door", "config_entry_id": "zha"}
      ],
      "entities": [
        {"entity_id": "media_player.tv", "device_id": "tv1"},
        {"entity_id": "media_player.tv_smart", "device_id": "tv2"},
        {"entity_id": "light.one", "device_id": "lamp1"},
        {"entity_id": "light.two", "device_id": "lamp2"},
        {"entity_id": "binary_sensor.door", "device_id": "door", "area_id": "hall"},
        {"entity_id": "sensor.door_battery", "device_id": "door", "entity_category": "diagnostic"}
      ],
      "entries": [
        {"entry_id": "tv", "domain": "samsungtv", "title": "TV", "supports_reconfigure": true},
        {"entry_id": "tv-smart", "domain": "samsungtv_smart", "title": "TV"},
        {"entry_id": "hue", "domain": "hue", "title": "Hue"},
        {"entry_id": "zha", "domain": "zha", "title": "Zigbee", "supports_remove_device": true}
      ],
      "states": [
        {"entity_id": "media_player.tv", "state": "unavailable", "attributes": {"device_class": "tv"}},
        {"entity_id": "media_player.tv_smart", "state": "unavailable", "attributes": {}},
        {"entity_id": "light.one", "state": "on", "attributes": {}},
        {"entity_id": "light.two", "state": "unavailable", "attributes": {}},
        {"entity_id": "binary_sensor.door", "state": "off", "attributes": {}},
        {"entity_id": "sensor.door_battery", "state": "9", "attributes": {"device_class": "battery"}}
      ]
    }
    """

    private struct Registry: Decodable {
        let devices: [DeviceRegistry.Entry]
        let entities: [DeviceRegistry.Entity]
        let entries: [DeviceRegistry.ConfigEntry]
        let states: [DeviceRegistry.ListedState]
    }

    private func devices(signIns: [String: Setup.ID] = [:]) throws -> [HomeDevice] {
        let all = try JSONDecoder().decode(Registry.self, from: Data(Self.registry.utf8))
        return DeviceRegistry(devices: all.devices, entities: all.entities, configEntries: all.entries, states: all.states)
            .list(signIns: signIns, kinds: ["samsungtv": "Samsung Smart TV"])
    }

    @Test func `a TV that two integrations know is one TV, and two lamps with one name stay two`() throws {
        #expect(try devices().map(\.id) == ["door", "tv1", "lamp1", "lamp2"])
    }

    @Test func `a device is offline when nothing of it answers`() throws {
        let devices = try devices()
        #expect(devices.filter { $0.trouble == .offline }.map(\.id) == ["tv1", "lamp2"])
        #expect(devices.first?.trouble == .battery(9))
    }

    @Test func `signing in again comes before anything else`() throws {
        #expect(try devices(signIns: ["tv": "flow"]).first { $0.id == "tv1" }?.trouble == .signIn("flow"))
    }

    @Test func `a device takes the room of its parts`() throws {
        let door = try #require(try devices().first)
        #expect(door.name == "Back Door")
        #expect(door.room == "hall")
        #expect(door.kind == .sensor)
    }

    @Test func `only what stands alone or may go alone can be removed`() throws {
        let devices = try devices()
        #expect(devices.filter(\.canRemove).map(\.id) == ["door", "tv1"])
        #expect(devices.first { $0.id == "tv1" }?.links == [
            HomeDevice.Link(id: "tv", name: "Samsung Smart TV", start: .change(entry: "tv", kind: "samsungtv")),
        ])
    }
}
