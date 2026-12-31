import SwiftUI
import WidgetKit

/// A room in the house widget. Tapping it switches its lights.
struct RoomLightsButton: View {
    let room: Room
    let space: FloorPlan.Space

    var body: some View {
        Button(intent: SwitchRoom(room: room.id, isOn: !room.isLit)) {
            // Not `invalidatableContent()`: around a button's whole label it makes taps open the app instead.
            RoomGlow(room: room, space: space)
        }
        .buttonStyle(.plain)
        .disabled(room.reachableLights.isEmpty)
        .accessibilityLabel("\(room.name) lights")
        .accessibilityValue(room.reachableLights.isEmpty ? "Offline" : room.isLit ? "On" : "Off")
    }
}
