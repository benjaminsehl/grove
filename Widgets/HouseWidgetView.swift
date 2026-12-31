import SwiftUI
import WidgetKit

struct HouseWidgetView: View {
    let entry: HouseEntry

    var body: some View {
        if let floor = entry.floor, let plan = FloorPlans.house?.plan(for: floor) {
            VStack(spacing: 10) {
                header(floor)
                HousePicture(plan: plan, rooms: floor.rooms) { RoomLightsButton(room: $0, space: $1) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(14)
        } else {
            Text("Open Grove to see your house here")
                .font(.footnote.weight(.semibold))
                .multilineTextAlignment(.center)
                .padding()
        }
    }

    private func header(_ floor: Floor) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading) {
                Text(entry.glance?.lights ?? "Last known lights").font(.headline)
                subtitle(floor).font(.caption).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            if let glance = entry.glance { facts(glance) }
        }
        .padding(.horizontal, 4)
    }

    private func subtitle(_ floor: Floor) -> Text {
        guard let glance = entry.glance else { return Text(floor.name) }
        return Text("\(floor.name), checked \(glance.seen, format: .dateTime.hour().minute())")
    }

    @ViewBuilder
    private func facts(_ glance: HouseGlance) -> some View {
        Group {
            if let door = glance.door {
                Label(door.status(isMoving: false), systemImage: door.symbol(isMoving: false))
                    .foregroundStyle(door.state == .locked ? AnyShapeStyle(.secondary) : AnyShapeStyle(.ember))
                    .accessibilityLabel("\(door.name): \(door.status(isMoving: false))")
            }
            if let inside = glance.inside {
                Text(inside.degrees).accessibilityLabel("\(inside.degrees) inside")
            }
        }
        .font(.subheadline.weight(.semibold))
        .fixedSize()
    }
}
