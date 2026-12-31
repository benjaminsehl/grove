/// One light a person can point at: a dimmer, a lamp, or a set that always moves together.
struct Light: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let name: String
    let isDimmable: Bool
    var state: LightState
    /// The colours it can be set to. Most lights have none.
    var colors: [LightColor] = []
    /// The one it was last seen in, if it is one of them.
    var color: LightColor?
    /// How it looks when it isn't white, also when that is none of these.
    var hue: LightHue?

    /// Choosing a colour turns the light on too.
    mutating func apply(_ change: DeviceState) {
        switch change {
        case .light(let state): self.state = state
        case .lit(let setting):
            state = .on(brightness: setting.level)
            if let color = setting.color { show(color) }
        case .color(let color):
            show(color)
            if !state.isOn { state = .on(brightness: nil) }
        default: break
        }
    }

    private mutating func show(_ color: LightColor) {
        self.color = color
        hue = color.hue
    }
}
