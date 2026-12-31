import SwiftUI

/// A room's controls over its picture. Closed, it has all the lights together and leaves the picture free.
struct RoomDrawer: View {
    let room: Room
    /// The height of the screen it can fill.
    let space: CGFloat
    /// For a wide screen, where it lies beside the middle of the picture.
    let startsOpen: Bool
    @State private var firstHeight = DrawerSize.row

    var body: some View {
        PullDrawer(subject: room.id, space: space, firstHeight: $firstHeight, startsOpen: startsOpen) { _ in
            RoomControls(room: room, part: .first)
        } more: { _ in
            RoomControls(room: room, part: .others)
        }
    }
}

#Preview {
    NavigationStack { RoomView(id: "kitchen") }
        .modifier(DemoPreview())
}
