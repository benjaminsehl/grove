import SwiftUI

/// The way to the doors, the appliances and the car. It shows the lock, and turns amber when any of them needs someone.
struct AroundButton: View {
    let house: House
    let open: () -> Void
    @Environment(HouseStore.self) private var store

    var body: some View {
        let door = house.doors.first { $0.needsYou || store.isPending($0.id) }
        let needsYou = door != nil || house.car?.trouble != nil || house.appliances.contains(where: \.needsYou)
        Button(action: open) {
            Image(systemName: symbol(of: door, needsYou: needsYou))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(needsYou ? AnyShapeStyle(.glow) : AnyShapeStyle(.primary))
                .frame(width: 34, height: 34)
                .glassEffect(in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Door, laundry and car")
        .accessibilityValue(needsYou ? "Needs you" : "All good")
    }

    private func symbol(of door: Door?, needsYou: Bool) -> String {
        if let door { return door.symbol(isMoving: store.isPending(door.id)) }
        return needsYou ? "bell.fill" : house.doors.first?.symbol(isMoving: false) ?? "house.fill"
    }
}
