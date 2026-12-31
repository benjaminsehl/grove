import Foundation

/// Everything the Devices page lists.
struct DeviceList: Equatable, Sendable {
    var devices: [HomeDevice] = []
    var found: [FoundDevice] = []
    var rooms: [DeviceRoom] = []

    var needsYou: [HomeDevice] { devices.filter { $0.trouble != nil } }

    /// The rooms that have something in them.
    var usedRooms: [DeviceRoom] { rooms.filter { !devices(in: $0.id).isEmpty } }

    /// Nil lists what is in no room.
    func devices(in room: DeviceRoom.ID?) -> [HomeDevice] {
        devices.filter { $0.room == room }
    }

    func devices(named words: String) -> [HomeDevice] {
        devices.filter { $0.name.localizedStandardContains(words) }
    }
}
