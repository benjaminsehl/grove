import SwiftUI

struct RoomPicker: View {
    @Binding var room: DeviceRoom.ID?
    @Environment(Devices.self) private var devices

    var body: some View {
        Picker("Room", selection: $room) {
            if room == nil { Text("None").tag(DeviceRoom.ID?.none) }
            ForEach(devices.list.rooms) { Text($0.name).tag(Optional($0.id)) }
        }
    }
}
