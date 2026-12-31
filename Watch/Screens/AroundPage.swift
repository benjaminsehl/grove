import SwiftUI

/// The doors, then the appliances and the car. Only the doors have something to press.
struct AroundPage: View {
    @Environment(HouseStore.self) private var store

    var body: some View {
        ScrollView {
            if let house = store.house {
                VStack(spacing: 8) {
                    if store.status != .live { Text("Last known state").font(.footnote).foregroundStyle(.secondary) }
                    ForEach(house.doors) { WatchDoor(door: $0) }
                    if !house.appliances.isEmpty {
                        ApplianceList(appliances: house.appliances).padding(.horizontal, 10).cardBackground()
                    }
                    if let car = house.car { CarCard(car: car).padding(.horizontal, 10).cardBackground() }
                }
            }
        }
        .navigationTitle("Around")
    }
}

/// A door and the way to lock or unlock it.
private struct WatchDoor: View {
    let door: Door
    @Environment(HouseStore.self) private var store

    var body: some View {
        let isMoving = store.isPending(door.id)
        VStack(spacing: 6) {
            TimelineView(.everyMinute) { context in
                DeviceStatus(
                    name: door.name,
                    status: [door.status(isMoving: isMoving), isMoving ? nil : door.sinceText(at: context.date)]
                        .compactMap(\.self).joined(separator: "\n"),
                    symbol: door.symbol(isMoving: isMoving),
                    needsYou: door.needsYou || isMoving
                )
            }
            DoorControl(door: door)
        }
        .sensoryFeedback(.success, trigger: isMoving) { wasMoving, isMoving in wasMoving && !isMoving }
    }
}

#Preview {
    NavigationStack { AroundPage() }.modifier(DemoPreview())
}
