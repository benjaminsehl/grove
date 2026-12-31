import SwiftUI

/// What matters beside the scenes, on every floor: the doors, the car and the machines that run. Then the way to the other scenes.
struct HousePanel: View {
    let controls: HouseControls
    let onChoose: (Room) -> Void

    var body: some View {
        ForEach(controls.doors) { DoorBar(door: $0) }
        if let alarm = controls.alarm { AlarmBar(alarm: alarm) }
        // The time left counts down by itself between updates.
        if !machines.isEmpty {
            TimelineView(.everyMinute) { context in
                Pairs(items: machines) { $0.tile(isWide: machines.count == 1, now: context.date) }
            }
        }
        Pairs(items: controls.rooms) { room in
            LightBar(name: room.name, lights: room.lights, status: room.status) { onChoose(room) }
        }
        ControlBar(symbol: "square.grid.2x2", name: "All scenes", page: .scenes) { EmptyView() }
    }

    private var machines: [Machine] {
        [controls.car.map(Machine.car)].compactMap(\.self) + controls.appliances.map(Machine.appliance)
    }
}

/// What shares a row with others, because it mostly tells and hardly needs a button.
private enum Machine: Identifiable {
    case car(Car), appliance(Appliance)

    var id: String {
        switch self {
        case .car(let car): car.id
        case .appliance(let appliance): appliance.id
        }
    }

    @MainActor @ViewBuilder
    func tile(isWide: Bool, now: Date) -> some View {
        switch self {
        case .car(let car): CarTile(car: car, isWide: isWide)
        case .appliance(let appliance):
            ControlBar(
                symbol: appliance.kind.symbol, name: appliance.kind.name, detail: appliance.briefStatus(at: now),
                needsYou: appliance.needsYou
            ) { EmptyView() }
        }
    }
}
