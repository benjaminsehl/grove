import Testing
@testable import Home

struct LightColorTests {
    private static let modes: JSONValue = .strings(["color_temp", "xy"])

    @Test func `a light offers the colours its modes allow`() {
        #expect(LightColor.available(on: Fixtures.light("on", ["supported_color_modes": Self.modes])) == LightColor.allCases)
        #expect(LightColor.available(on: Fixtures.light("on", ["supported_color_modes": .strings(["color_temp"])]))
            == [.candle, .warm, .neutral, .daylight])
        #expect(LightColor.available(on: Fixtures.light("on")).isEmpty)
    }

    @Test func `a colour is asked for the way Home Assistant expects`() {
        #expect(HouseCommand.setColor("light.den", .warm).serviceCall == [
            "type": "call_service", "domain": "light", "service": "turn_on",
            "service_data": .object(["color_temp_kelvin": .number(2700)]),
            "target": .object(["entity_id": .strings(["light.den"])]),
        ])
        #expect(LightColor.red.serviceData == ["hs_color": .array([.number(5), .number(90)])])
    }

    @Test(arguments: [
        (2702.0, LightColor.warm), (2203, .candle), (6535, .daylight), (3200, nil),
    ])
    func `a white is recognised when the light rounds it`(kelvin: Double, expected: LightColor?) {
        // A light in a white mode also reports that white as a hue, which must not count as a colour.
        let light = Fixtures.light("on", [
            "supported_color_modes": Self.modes, "color_mode": "color_temp", "color_temp_kelvin": .number(kelvin),
            "hs_color": .array([.number(5), .number(60)]),
        ])
        #expect(LightColor(shownBy: light) == expected)
    }

    @Test(arguments: [
        (5.0, 90.0, LightColor.red), (355, 85, .red), (258, 70, .violet), (120, 90, nil), (5, 20, nil),
    ])
    func `a colour is recognised when the light comes close`(hue: Double, saturation: Double, expected: LightColor?) {
        let light = Fixtures.light("on", [
            "supported_color_modes": Self.modes, "color_mode": "xy", "hs_color": .array([.number(hue), .number(saturation)]),
        ])
        #expect(LightColor(shownBy: light) == expected)
    }

    @Test func `choosing a colour turns the light on, and waits for the house to show it`() {
        let house = House.demo
        #expect(!house.confirms(.color(.violet), for: "living.lamp"))
        let changed = house.setting(["living.lamp": .color(.violet)])
        #expect(changed.room("living")?.lights.first?.state.isOn == true)
        #expect(changed.confirms(.color(.violet), for: "living.lamp"))
        #expect(!changed.setting(["living.lamp": .light(.off)]).confirms(.color(.violet), for: "living.lamp"))
    }

    @Test(arguments: [
        ("rgb", 9.6, 100.0, true), ("hs", 120, 90, true), ("color_temp", 5, 90, false), ("xy", 28, 65, false), ("xy", 200, 8, false),
    ])
    func `a light has a hue unless it shows a white`(mode: String, hue: Double, saturation: Double, isColored: Bool) {
        let light = Fixtures.light("on", ["color_mode": .string(mode), "hs_color": .array([.number(hue), .number(saturation)])])
        #expect((LightHue(shownBy: light) != nil) == isColored)
    }

    @Test func `red lamps leave little but red, and white ones everything`() throws {
        var lamp = Light(id: "1", name: "Lamp", isDimmable: true, state: .on(brightness: 0.5))
        #expect([lamp].tint == .one)
        lamp.apply(.color(.red))
        let red = [lamp].tint
        #expect(red.x == 1 && red.y < 0.1 && red.z < 0.1)
        let white = Light(id: "2", name: "White", isDimmable: true, state: .on(brightness: 0.5))
        let both = [lamp, white].tint
        #expect(both.x == 1 && both.y > 0.4 && both.y < 0.6)
        lamp.apply(.color(.warm))
        #expect([lamp].tint == .one)
        lamp.apply(.color(.red))
        lamp.apply(.light(.off))
        #expect([lamp].tint == .one)
    }
}
