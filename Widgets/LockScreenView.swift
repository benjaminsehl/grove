import SwiftUI
import WidgetKit

/// Without recent news it is only a way into the app, and never says that a door is locked.
struct LockScreenView: View {
    let entry: LockScreenEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let glance = entry.glance {
            switch family {
            case .accessoryInline: line(glance)
            case .accessoryRectangular: details(glance)
            default: circle(glance)
            }
        } else {
            switch family {
            case .accessoryInline: Label("Grove", systemImage: "house.fill")
            case .accessoryRectangular: noNews
            default: GlanceCircle(symbol: "house.fill", text: nil, label: "Grove")
            }
        }
    }

    /// Shares one line with the date, so it has to stay short.
    private func line(_ glance: HouseGlance) -> some View {
        let facts = [glance.door?.status(isMoving: false), "\(glance.litRooms) lit", glance.inside?.degrees]
        return Label(
            facts.compactMap(\.self).joined(separator: ", "),
            systemImage: glance.door?.symbol(isMoving: false) ?? "lightbulb.fill"
        )
    }

    private func details(_ glance: HouseGlance) -> some View {
        VStack(alignment: .leading) {
            if let door = glance.door {
                Label(door.status(isMoving: false), systemImage: door.symbol(isMoving: false))
                    .font(.headline)
                    .widgetAccentable()
                    .accessibilityLabel("\(door.name): \(door.status(isMoving: false))")
            }
            Text(glance.lightsAndInside).minimumScaleFactor(0.8)
            Text("Checked \(glance.seen, format: .dateTime.hour().minute())")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var noNews: some View {
        VStack(alignment: .leading) {
            Label("Grove", systemImage: "house.fill").font(.headline).widgetAccentable()
            Text("Tap to check the house").foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func circle(_ glance: HouseGlance) -> some View {
        switch entry.fact {
        case .lights:
            GlanceCircle(symbol: "lightbulb.fill", text: "\(glance.litRooms) lit", label: glance.lights)
        case .door:
            let status = glance.door?.status(isMoving: false)
            GlanceCircle(
                symbol: glance.door?.symbol(isMoving: false) ?? "lock.slash.fill", text: status ?? "None",
                label: "\(glance.door?.name ?? "Door"): \(status ?? "None")"
            )
        case .temperature:
            let inside = glance.inside?.degrees ?? "Unknown"
            GlanceCircle(symbol: "thermometer.medium", text: inside, label: "Inside: \(inside)")
        }
    }
}
