import Scanner
import SwiftUI

/// The room someone opened, or the one they went to from there through its doorways. Going back leaves them all.
struct RoomPage: View {
    let start: Passage
    @Environment(HouseStore.self) private var store
    @State private var passage: Passage?
    @State private var scan: ScanRoom?

    var body: some View {
        let name = (passage ?? start).room
        let room = store.house?.rooms.first { $0.name.fileName == name.fileName }
        Group {
            if let folder = RoomPicture.folder(named: name) {
                pictureAndControls(name, room, folder)
            } else if let room {
                ScrollView {
                    VStack(spacing: 0) {
                        RoomPortrait(room: room)
                        RoomControls(room: room).padding()
                    }
                }
            } else {
                ContentUnavailableView("This room has no picture yet", systemImage: "cube.transparent")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.backdrop)
        .navigationTitle(name)
        .toolbar { scanButton(name) }
        .fullScreenCover(item: $scan) { ScanCover(room: $0) }
    }

    /// A quiet way to this room's photos and sizes. The Porch and garden have none.
    @ToolbarContentBuilder private func scanButton(_ name: String) -> some ToolbarContent {
        let floor = store.house?.floors.first { $0.rooms.contains { $0.name.fileName == name.fileName } }
        if let place = ScanRoom(named: name, on: floor?.name) {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Photos and sizes", systemImage: "camera.viewfinder") { scan = place }
                .tint(.secondary)
            }
            .sharedBackgroundVisibility(.hidden)
        }
    }

    /// The picture fills the screen. The controls are in a drawer over its lower edge, on the right of a wide screen.
    /// A room that Home Assistant doesn't know has none.
    private func pictureAndControls(_ name: String, _ room: Room?, _ folder: URL) -> some View {
        ZStack {
            LiveRoom(
                folder: folder, name: name, heading: (passage ?? start).heading,
                hasControlsBelow: room != nil
            ) { passage = $0 }
            if let room {
                GeometryReader { proxy in
                    let isWide = proxy.size.width > proxy.size.height
                    RoomDrawer(room: room, space: proxy.size.height, startsOpen: isWide)
                        .frame(maxWidth: isWide ? min(380, proxy.size.width * 0.4) : nil)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isWide ? .bottomTrailing : .bottom)
                }
            }
        }
    }
}

#Preview {
    NavigationStack { RoomPage(start: Passage(room: "Landing")) }
        .modifier(DemoPreview())
}
