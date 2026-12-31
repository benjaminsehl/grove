import SwiftUI

/// The room tapped last: its lights all together. Its name opens the room.
struct RoomBar: View {
    let house: House
    let room: Room
    var height = DrawerSize.row
    @Environment(HouseStore.self) private var store

    var body: some View {
        if room.lights.isEmpty {
            ControlBar(symbol: "door.left.hand.open", name: room.name, page: page, height: height) { EmptyView() }
        } else {
            LightBar(name: room.name, lights: room.lights, status: room.status, page: page, height: height) { store.toggle(room) }
        }
    }

    private var page: HomePage? { house.page(for: room, named: room.name) }
}

/// The way back from a room beside the house on a wide screen, which has no drawer to pull down.
struct CloseRoom: View {
    let name: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .glassEffect(.regular.interactive(), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close \(name)")
    }
}

/// Each light in the room tapped last, its scenes and whatever else is in it.
struct RoomPanel: View {
    let house: House
    let room: Room

    var body: some View {
        ForEach(house.features(of: room)) { RoomFeatureRow(feature: $0) }
    }
}
