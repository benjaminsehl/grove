/// A room that a device can be in, also one with nothing in it yet.
struct DeviceRoom: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
}
