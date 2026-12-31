import SwiftUI
import WidgetKit

/// One floor of the house from above. It knows only the plan and the rooms, and whoever uses it draws each room.
struct HousePicture<RoomView: View>: View {
    let plan: FloorPlan
    let rooms: [Room]
    /// What to show, when that is more than the plan.
    var area: CGRect?
    @ViewBuilder let roomView: (Room, FloorPlan.Space) -> RoomView
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        let bounds = (area ?? plan.bounds).insetBy(dx: -0.5, dy: -0.5)
        // A tinted Home Screen paints everything one color, so there only see-through shapes can be told apart.
        let isTinted = renderingMode != .fullColor
        ZStack {
            PlanShape(plan.ground, in: bounds).fill(.primary.opacity(0.04))
            PlanShape(plan.spaces.flatMap(\.outlines), in: bounds).fill(.card.opacity(isTinted ? 0.12 : 1))
            GeometryReader { proxy in
                ForEach(rooms) { picture(of: $0, in: bounds, size: proxy.size) }
            }
            PlanShape(plan.walls, in: bounds).fill(.wall.opacity(isTinted ? 0.4 : 1)).allowsHitTesting(false)
            PlanShape(plan.windows, in: bounds).fill(.window.opacity(isTinted ? 0.4 : 1)).allowsHitTesting(false)
        }
        .aspectRatio(bounds.width / bounds.height, contentMode: .fit)
    }

    @ViewBuilder
    private func picture(of room: Room, in bounds: CGRect, size: CGSize) -> some View {
        if let space = plan.space(for: room) {
            let frame = frame(of: space, in: bounds, size: size)
            roomView(room, space)
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)
        }
    }

    private func frame(of space: FloorPlan.Space, in bounds: CGRect, size: CGSize) -> CGRect {
        PlanShape(space.outlines, in: bounds).path(in: CGRect(origin: .zero, size: size)).boundingRect
    }
}
