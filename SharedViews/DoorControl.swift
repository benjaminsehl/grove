import SwiftUI

/// Moves one door. Locking takes a tap, and unlocking takes a slide, so a stray touch can't open the house.
/// The last known state may be old, so it only works on a live connection.
struct DoorControl: View {
    let door: Door
    @Environment(HouseStore.self) private var store

    var body: some View {
        VStack(spacing: 12) {
            if door.state != .locked {
                Button { store.lock(door) } label: {
                    Text("Lock")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: SlideButton.height)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .modifier(CardBackground(shape: .capsule))
            }
            // A jammed lock can be anywhere, so it gets both.
            if door.state == .locked || door.state == .jammed {
                SlideButton(title: "Slide to unlock", action: "Unlock") { store.unlock(door) }
            }
        }
        .disabled(store.status != .live || store.isPending(door.id) || door.state == .unreachable)
    }
}
