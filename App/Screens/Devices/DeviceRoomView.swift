import SwiftUI

/// What is in one room, or in none.
struct DeviceRoomView: View {
    let room: DeviceRoom.ID?
    let name: String
    @Environment(Devices.self) private var devices

    var body: some View {
        List(devices.list.devices(in: room)) { DeviceLine(device: $0).listRowBackground(Color.card) }
            .pageBackdrop()
            .navigationTitle(name)
            .navigationBarTitleDisplayMode(.inline)
    }
}
