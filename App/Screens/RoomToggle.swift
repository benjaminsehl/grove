import SwiftUI

/// One switch for every light in a room.
struct RoomToggle: View {
    let room: Room
    @Environment(HouseStore.self) private var store

    var body: some View {
        Toggle("\(room.name) lights", isOn: Binding { room.isLit } set: { _ in store.toggle(room) })
            .labelsHidden()
            .disabled(room.reachableLights.isEmpty)
            .sensoryFeedback(.selection, trigger: room.isLit)
    }
}
