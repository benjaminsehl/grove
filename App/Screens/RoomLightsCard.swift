import SwiftUI

/// One switch for every light in a room, on a card of its own.
struct RoomLightsCard: View {
    let room: Room
    let title: String

    var body: some View {
        HStack {
            Text(title).font(.body.weight(.semibold))
            Spacer()
            RoomToggle(room: room)
        }
        .padding(16)
        .cardBackground()
    }
}
