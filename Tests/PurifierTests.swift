import Testing
@testable import Home

/// A purifier the way Home Assistant lists one: a fan, a light on the gadget itself, a lock for small hands,
/// two sensors, and automations that run it. Its fan is only called "Fan", so its device has to say which one.
struct PurifierTests {
    private let blueprint = HouseBlueprint(registry: Self.registry, states: Self.states)
    private var house: House { blueprint.house(from: Self.states) }

    @Test func `a purifier is in its room, with how it runs, its air and its filter`() {
        let purifier = Fan(
            id: "fan.nursery_purifier", name: "Purifier", state: .on, speedStep: 0.01098901098901099,
            presets: ["auto", "night"], preset: "auto", dust: 0, filterLeft: 0.83
        )
        #expect(house.room("nursery")?.fans == [purifier])
        #expect(purifier.hasSettings)
    }

    @Test func `while it picks its own speed, the page says so instead of showing none`() {
        let auto = house.room("nursery")?.fans.first
        #expect(auto?.status == "Auto")
        #expect(auto?.speedText == "Set by Auto")
        #expect(auto?.applying(.speed(0.4)).speedText == "40%")
        #expect(auto?.applying(.power(false)).speedText == "Off")
        #expect(Fan(id: "f", name: "Fan", state: .on, speedStep: 0.1).speedText == "On")
    }

    @Test func `every speed it is sent is one it can confirm`() throws {
        let purifier = try #require(house.room("nursery")?.fans.first)
        for step in 1...91 {
            let wanted = purifier.nearestSpeed(to: Double(step) / 91)
            // Home Assistant rounds the whole percent it gets up to a step, and reports a whole percent back.
            let sent = (wanted * 100).rounded(.down)
            let reported = ((sent * 0.91).rounded(.up) * 100 / 91).rounded(.down) / 100
            #expect(purifier.applying(.speed(reported)).satisfies(.speed(wanted)), "step \(step)")
        }
    }

    @Test func `its own light is not one of the room's lights`() {
        #expect(house.room("nursery")?.lights.map(\.id) == ["light.nursery_lamp"])
        #expect(house.room("nursery")?.isLit == false)
    }

    @Test func `the app leaves its child lock and automations alone`() {
        #expect(Set(blueprint.entityIDs) == [
            "light.nursery_lamp", "fan.nursery_purifier", "sensor.nursery_purifier_pm_2_5",
            "sensor.nursery_purifier_filter_life",
        ])
    }

    private static let registry = Registry(
        floors: [.init(floor_id: "top", name: "Top", level: 1)],
        areas: [.init(area_id: "nursery", name: "Kid's Room", floor_id: "top")],
        devices: [.init(id: "purifier", name: "Spare Purifier", name_by_user: "Kid’s Room Purifier", area_id: "nursery")],
        entities: [
            entity("light.nursery_lamp", "Nursery Lamp", device: nil, area: "nursery"),
            entity("fan.nursery_purifier", "Fan"),
            entity("light.nursery_purifier_led", "LED"),
            entity("switch.nursery_purifier_child_lock", "Child Lock"),
            entity("sensor.nursery_purifier_pm_2_5", "PM2.5"),
            entity("sensor.nursery_purifier_filter_life", "Filter Life"),
            entity("automation.nursery_purifier_sleep_mode", "Nursery purifier - Sleep mode", device: nil),
        ]
    )

    private static let states: [String: EntityState] = [
        "light.nursery_lamp": Fixtures.light("off"),
        "fan.nursery_purifier": EntityState(state: "on", attributes: [
            "percentage": .null, "percentage_step": .number(1.098901098901099), "supported_features": .number(57),
            "preset_modes": .strings(["auto", "night"]), "preset_mode": "auto",
        ]),
        "light.nursery_purifier_led": Fixtures.light("on", ["brightness": .number(255)]),
        "switch.nursery_purifier_child_lock": EntityState(state: "off", attributes: [:]),
        "sensor.nursery_purifier_pm_2_5": EntityState(state: "0", attributes: [:]),
        "sensor.nursery_purifier_filter_life": EntityState(state: "83", attributes: [:]),
        "automation.nursery_purifier_sleep_mode": EntityState(state: "on", attributes: [:]),
    ]

    private static func entity(
        _ id: String, _ name: String, device: String? = "purifier", area: String? = nil, category: String? = nil
    ) -> Registry.Entity {
        .init(
            entity_id: id, name: name, original_name: nil, device_id: device,
            area_id: area, hidden_by: nil, entity_category: category, platform: nil
        )
    }
}
