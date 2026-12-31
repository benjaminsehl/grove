import SwiftUI
import WidgetKit

/// A room in the house picture, as bright as its lights.
struct RoomGlow: View {
    let room: Room
    let space: FloorPlan.Space
    var showsName = true
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        let shape = PlanShape(space.outlines, in: CGRect(around: space.outlines.joined()))
        ZStack {
            shape.fill(.glow.opacity(glow))
                .shadow(color: .glow.opacity(room.brightness * 0.6), radius: 14)
                .widgetAccentable()
            Text(room.name)
                .font(.caption.weight(.semibold))
                .foregroundStyle(textColor)
                .multilineTextAlignment(.center)
                .lineLimit(room.name.split(separator: " ").count)
                .minimumScaleFactor(0.7)
                .padding(2)
                .opacity(showsName ? 1 : 0)
        }
        .contentShape(shape)
        .animation(.smooth, value: room.brightness)
    }

    /// Fainter on a tinted Home Screen, where the name is the same color as the light behind it.
    private var glow: Double {
        guard room.isLit else { return 0 }
        return (0.3 + 0.6 * room.brightness) * (renderingMode == .fullColor ? 1 : 0.5)
    }

    /// Dark text on a bright room, so the name stays readable.
    private var textColor: Color {
        if room.reachableLights.isEmpty { return .secondary }
        return room.brightness > 0.4 ? .black : .primary
    }
}
