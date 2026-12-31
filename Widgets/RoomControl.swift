import AppIntents
import SwiftUI
import WidgetKit

/// A Control Center switch for every light in one room.
struct RoomControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: "room", provider: RoomControlProvider()) { room in
            ControlWidgetToggle(room.name, isOn: room.isLit, action: SwitchRoom(room: room.id, isOn: !room.isLit)) { isOn in
                Label(isOn ? "On" : "Off", systemImage: isOn ? "lightbulb.fill" : "lightbulb")
            }
            .tint(.glow)
        }
        .displayName("Room Lights")
        .description("Switches every light in a room.")
        .promptsForUserConfiguration()
    }
}
