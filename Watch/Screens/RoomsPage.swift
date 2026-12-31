import SwiftUI

/// The rooms of a floor by name, also the ones its picture can't show.
struct RoomsPage: View {
    let floor: Floor.ID
    @Environment(HouseStore.self) private var store

    var body: some View {
        if let floor = store.house?.picturedFloor(floor) {
            List(floor.rooms.filter { !$0.lights.isEmpty || !$0.fans.isEmpty }) { RoomRow(room: $0) }
                .navigationTitle(floor.name)
        }
    }
}

#Preview {
    NavigationStack { RoomsPage(floor: "main") }.modifier(DemoPreview())
}
