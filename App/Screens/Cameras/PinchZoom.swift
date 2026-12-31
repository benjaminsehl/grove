import SwiftUI

/// Lets two fingers or a double tap bring a picture closer, and one finger move it from there.
struct PinchZoom: ViewModifier {
    @State private var scale: CGFloat = 1
    @State private var offset = CGSize.zero
    @State private var size = CGSize.zero
    @GestureState private var pinch: CGFloat = 1
    @GestureState private var drag = CGSize.zero

    private static let closest: CGFloat = 5

    func body(content: Content) -> some View {
        let shownScale = limited(scale * pinch)
        let shownOffset = limited(offset + drag, at: shownScale)
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .scaleEffect(shownScale)
            .offset(shownOffset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(.rect)
            .clipped()
            .onTapGesture(count: 2) { withAnimation(.snappy) { zoom(to: scale > 1 ? 1 : 2.5) } }
            .gesture(pinching)
            .simultaneousGesture(dragging, isEnabled: scale > 1)
            .accessibilityZoomAction { action in zoom(to: scale * (action.direction == .zoomIn ? 1.5 : 1 / 1.5)) }
    }

    private var pinching: some Gesture {
        MagnifyGesture()
            .updating($pinch) { value, pinch, _ in pinch = value.magnification }
            .onEnded { zoom(to: scale * $0.magnification) }
    }

    private var dragging: some Gesture {
        DragGesture()
            .updating($drag) { value, drag, _ in drag = value.translation }
            .onEnded { offset = limited(offset + $0.translation, at: scale) }
    }

    private func zoom(to scale: CGFloat) {
        self.scale = limited(scale)
        offset = limited(offset, at: self.scale)
    }

    private func limited(_ scale: CGFloat) -> CGFloat { min(max(scale, 1), Self.closest) }

    /// Keeps the picture's edges from coming further in than they were.
    private func limited(_ offset: CGSize, at scale: CGFloat) -> CGSize {
        let room = CGSize(width: size.width * (scale - 1) / 2, height: size.height * (scale - 1) / 2)
        return CGSize(
            width: min(max(offset.width, -room.width), room.width),
            height: min(max(offset.height, -room.height), room.height)
        )
    }
}

private func + (one: CGSize, other: CGSize) -> CGSize {
    CGSize(width: one.width + other.width, height: one.height + other.height)
}
