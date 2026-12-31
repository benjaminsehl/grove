/// Something new on the network that Home Assistant can add.
struct FoundDevice: Identifiable, Equatable, Sendable {
    /// The setup that waits for it.
    let id: Setup.ID
    let name: String
    var isCamera = false
}
