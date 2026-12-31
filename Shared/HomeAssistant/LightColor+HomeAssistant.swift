extension LightSetting {
    /// The state as a scene in Home Assistant describes it, where brightness runs to 255.
    var homeAssistantState: [String: JSONValue] {
        var state: [String: JSONValue] = ["state": "on"]
        if let level { state["brightness"] = .number((level * 255).rounded()) }
        if let color {
            state.merge(color.serviceData) { $1 }
            state["color_mode"] = color.serviceData["hs_color"] == nil ? "color_temp" : "hs"
        }
        return state
    }
}

extension LightColor {
    /// How to ask for a colour: whites in kelvin, the others as hue and saturation.
    private enum Recipe {
        case white(kelvin: Double)
        case color(hue: Double, saturation: Double)
    }

    private var recipe: Recipe {
        switch self {
        case .candle: .white(kelvin: 2200)
        case .warm: .white(kelvin: 2700)
        case .neutral: .white(kelvin: 4000)
        case .daylight: .white(kelvin: 6500)
        case .red: .color(hue: 5, saturation: 90)
        case .violet: .color(hue: 265, saturation: 75)
        }
    }

    var serviceData: [String: JSONValue] {
        switch recipe {
        case .white(let kelvin): ["color_temp_kelvin": .number(kelvin)]
        case .color(let hue, let saturation): ["hs_color": .array([.number(hue), .number(saturation)])]
        }
    }

    /// Nil for the whites.
    var hue: LightHue? {
        guard case .color(let hue, let saturation) = recipe else { return nil }
        return LightHue(degrees: hue, saturation: saturation / 100)
    }

    /// The colours a light takes, from the modes it lists.
    static func available(on light: EntityState) -> [LightColor] {
        let modes = Set(light.attributes["supported_color_modes"]?.strings ?? [])
        return allCases.filter {
            switch $0.recipe {
            case .white: modes.contains("color_temp")
            case .color: !modes.isDisjoint(with: ["hs", "rgb", "rgbw", "rgbww", "xy"])
            }
        }
    }

    /// The colour a light shows now, or nil when it is none of these. Lights round what they are asked for,
    /// and few can make every colour exactly, so close counts.
    init?(shownBy light: EntityState) {
        let isWhite = light.attributes["color_mode"]?.string == "color_temp"
        let kelvin = light.attributes["color_temp_kelvin"]?.number
        let color = light.attributes["hs_color"]?.numbers
        let match = Self.available(on: light).first {
            switch $0.recipe {
            case .white(let wanted):
                guard isWhite, let kelvin else { return false }
                return abs(kelvin - wanted) < wanted * 0.06
            case .color(let hue, _):
                guard !isWhite, let color, color.count == 2, color[1] > 40 else { return false }
                let distance = abs(color[0] - hue)
                return min(distance, 360 - distance) < 25
            }
        }
        guard let match else { return nil }
        self = match
    }
}

extension LightHue {
    /// Nil for a light that is off, or shows a white. A light in a white mode also reports that white as a hue.
    init?(shownBy light: EntityState) {
        guard let mode = light.attributes["color_mode"]?.string, ["hs", "rgb", "rgbw", "rgbww", "xy"].contains(mode),
              let color = light.attributes["hs_color"]?.numbers, color.count == 2
        else { return nil }
        self.init(degrees: color[0], saturation: color[1] / 100)
    }
}
