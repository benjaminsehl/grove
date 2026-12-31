/// One thing in the house that someone could point at, however many times Home Assistant lists it.
struct HomeDevice: Identifiable, Equatable, Sendable {
    enum Kind: Sendable {
        case light, fan, climate, tv, speaker, projector, camera, lock, cover, appliance, sensor, other
    }

    /// Something to fix.
    enum Trouble: Equatable, Sendable {
        /// It has to be signed in to again, in this setup.
        case signIn(Setup.ID)
        case offline
        /// From 0 to 100, or nil for a battery that only says that it is low.
        case battery(Int?)
    }

    /// A way to change how the house reaches it, such as its address.
    struct Link: Identifiable, Equatable, Sendable {
        /// The Home Assistant config entry.
        let id: String
        /// What it goes through, such as "Samsung Smart TV".
        let name: String
        let start: SetupStart
    }

    let id: String
    var name: String
    var room: DeviceRoom.ID?
    var kind = Kind.other
    var trouble: Trouble?
    /// Its camera entity, for a picture.
    var camera: String?
    var links: [Link] = []
    var canRetry = false
    var canRemove = false
}
