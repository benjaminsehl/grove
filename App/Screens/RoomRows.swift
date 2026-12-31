import SwiftUI

/// Some rooms, such as those on one floor, as a list.
struct RoomRows: View {
    let rooms: [Room]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rooms) { room in
                RoomRow(room: room)
                if room.id != rooms.last?.id { Divider() }
            }
        }
        .padding(.horizontal, 16)
        .cardBackground()
    }
}
