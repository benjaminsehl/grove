import SwiftUI

/// A room from somewhere else than its floor's picture, such as the back of the house for the Backyard. Holding it
/// switches its lights. Empty for a room without such a picture.
struct RoomPortrait: View {
    let room: Room
    @Environment(HouseStore.self) private var store

    var body: some View {
        if let scene = FloorScene.portrait(of: room), let space = scene.spaces.first(where: { $0.isNamed(after: room) }) {
            FloorPhoto(scene: scene, rooms: [space.id: room], showsNames: false, onHold: { store.toggle($0) })
                // The same lights are among the controls below.
                .accessibilityHidden(true)
        }
    }
}
