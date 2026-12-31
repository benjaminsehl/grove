import SwiftUI

/// The name of a room in a floor's picture. It is fainter for a room with no lights to switch, and bright
/// for the one whose controls are in view.
struct SpaceName: View {
    let space: FloorScene.Space
    let room: Room?
    var isChosen = false

    var body: some View {
        Text(room?.name ?? space.name)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(isChosen ? AnyShapeStyle(.black) : AnyShapeStyle(.primary.opacity(isLive ? 1 : 0.6)))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(isChosen ? AnyShapeStyle(.glow) : AnyShapeStyle(.label), in: .capsule)
            .fixedSize()
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .allowsHitTesting(false)
            // The button under it says the name.
            .accessibilityHidden(room != nil || opensPicture)
    }

    private var isLive: Bool { room.map { !$0.reachableLights.isEmpty } ?? opensPicture }

    private var opensPicture: Bool { room == nil && RoomPicture.folder(named: space.name) != nil }
}
