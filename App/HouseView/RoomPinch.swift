import SwiftUI

/// Two fingers bring a floor's picture closer. Far enough, they go into the room between them. Otherwise it settles back.
struct RoomPinch: ViewModifier {
    let isEnabled: Bool
    /// The size of the floor, with the ground around it.
    let size: CGSize
    /// Gets where the fingers met on it, and how much larger it is by now. Returns whether a room opens there.
    let onOpen: (CGPoint, CGFloat) -> Bool
    @GestureState private var isDown = false
    @State private var middle = CGPoint.zero
    @State private var scale: CGFloat = 1
    @State private var hasOpened = false
    @State private var openings = 0

    /// How much larger the picture gets before a room opens, and at most.
    private static let enough: CGFloat = 1.3
    private static let most: CGFloat = 1.6

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale, anchor: UnitPoint(x: middle.x / max(size.width, 1), y: middle.y / max(size.height, 1)))
            .contentShape(.rect)
            .simultaneousGesture(pinch, isEnabled: isEnabled)
            .onChange(of: isDown) { if !isDown { letGo() } }
            .sensoryFeedback(.impact, trigger: openings)
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .updating($isDown) { _, isDown, _ in isDown = true }
            .onChanged { value in
                guard !hasOpened else { return }
                middle = value.startLocation
                scale = min(max(value.magnification, 1), Self.most)
                if scale >= Self.enough, onOpen(middle, scale) {
                    hasOpened = true
                    openings += 1
                }
            }
    }

    private func letGo() {
        guard hasOpened else { return withAnimation(.snappy) { scale = 1 } }
        // The flight into the room starts from the larger picture, and covers it before this.
        Task {
            try? await Task.sleep(for: .seconds(1))
            scale = 1
            hasOpened = false
        }
    }
}

extension CGRect {
    /// Larger, with one point staying where it is.
    func scaled(by scale: CGFloat, around point: CGPoint) -> CGRect {
        CGRect(
            x: point.x + (minX - point.x) * scale, y: point.y + (minY - point.y) * scale,
            width: width * scale, height: height * scale
        )
    }
}
