import SwiftUI
import WidgetKit

struct TileButton: View {
    let tile: HouseTile
    let isLive: Bool

    var body: some View {
        switch tile {
        case .room(let room):
            let isLit = isLive && room.isLit
            Button(intent: SwitchRoom(room: room.id, isOn: !room.isLit)) {
                label(room.name, symbol: isLit ? "lightbulb.fill" : "lightbulb", isLit: isLit)
            }
            .buttonStyle(.plain)
            .disabled(isLive && room.reachableLights.isEmpty)
            .accessibilityLabel("\(room.name) lights")
            .accessibilityValue(isLive ? (isLit ? "On" : "Off") : "Not known")
        case .scene(let scene):
            Button(intent: RunScene(scene: scene.id)) {
                label(scene.name, symbol: scene.symbol, isLit: false)
            }
            .buttonStyle(.plain)
        }
    }

    private func label(_ name: String, symbol: String, isLit: Bool) -> some View {
        VStack(alignment: .leading) {
            Image(systemName: symbol)
                .font(.callout)
                .foregroundStyle(isLit ? AnyShapeStyle(.ember) : AnyShapeStyle(.secondary))
                .widgetAccentable()
                .invalidatableContent()
            Spacer(minLength: 0)
            Text(name).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(isLit ? AnyShapeStyle(.glow.opacity(0.2)) : AnyShapeStyle(.card), in: .rect(cornerRadius: 16))
    }
}
