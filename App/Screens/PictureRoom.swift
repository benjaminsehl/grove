import SwiftUI

/// A room in the house picture. Tapping it shows its controls.
struct PictureRoom: View {
    let room: Room
    let space: FloorPlan.Space
    let action: () -> Void

    var body: some View {
        Button(action: action) { RoomGlow(room: room, space: space) }
            .buttonStyle(.plain)
            .accessibilityLabel("\(room.name) lights")
            .accessibilityValue(room.reachableLights.isEmpty ? "Offline" : room.isLit ? "On" : "Off")
    }
}
