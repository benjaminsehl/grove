import SwiftUI

/// A room with the switch for its lights. Its name opens it.
struct RoomRow: View {
    let room: Room
    @Environment(HouseStore.self) private var store

    var body: some View {
        if room.lights.isEmpty {
            NavigationLink(room.name, value: WatchPage.room(room.id)).font(.body.weight(.semibold))
        } else {
            SwitchRow(
                name: room.name, status: room.status, symbol: "lightbulb.fill", isOn: room.isLit,
                isReachable: !room.reachableLights.isEmpty, page: .room(room.id)
            ) {
                store.toggle(room)
            }
        }
    }
}
