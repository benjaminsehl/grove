/// Something Home Assistant knows how to add, such as "JVC Projector".
struct DeviceKind: Identifiable, Equatable, Sendable {
    /// What Home Assistant calls it, such as `jvc_projector`.
    let id: String
    let name: String
    /// Whether the house already has one.
    var isUsed = false

    /// Whether Apple's sheet adds it. Home Assistant has to have Matter first, which is a setup like any other.
    var isMatter: Bool { id == "matter" && isUsed }

    static let homeKit = DeviceKind(id: "homekit_controller", name: "HomeKit")
}
