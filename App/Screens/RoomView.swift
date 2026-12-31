import SwiftUI

/// One room: its 3D picture if it has one, and its controls.
struct RoomView: View {
    let id: Room.ID
    var heading: Float?
    @Environment(HouseStore.self) private var store

    var body: some View {
        if let room = store.house?.room(id) { RoomPage(start: Passage(room: room.name, heading: heading)) }
    }
}

#Preview {
    NavigationStack { RoomView(id: "kitchen") }
        .modifier(DemoPreview())
}
