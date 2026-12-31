import MetalKit
import SwiftUI

/// The Metal view that shows a room's finished picture, and passes on what fingers do.
struct RoomPictureCanvas: UIViewRepresentable {
    let picture: RoomPicture
    let levels: RoomPictureRenderer.Levels
    let weather: RoomWeather
    let happening: Happening?
    let lamps: LampTouches
    let yaw: Float
    /// Whether nothing covers the picture any more.
    let isInView: Bool
    let hasControlsBelow: Bool
    let onDoorway: (Doorway) -> Void
    let onLeave: () -> Void

    func makeCoordinator() -> LookGestures { LookGestures() }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: picture.layers.first?.brightness.device)
        view.colorPixelFormat = .bgra8Unorm
        view.drawOnlyWhenAsked()
        context.coordinator.viewer = RoomPictureRenderer(
            picture: picture, format: view.colorPixelFormat, levels: levels, yaw: yaw,
            hasControlsBelow: hasControlsBelow
        )
        view.delegate = context.coordinator.viewer
        context.coordinator.lamps = lamps
        context.coordinator.onDoorway = onDoorway
        context.coordinator.onLeave = onLeave
        context.coordinator.listen(to: view)
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {
        context.coordinator.viewer?.light(levels, in: view)
        context.coordinator.viewer?.show(weather, in: view)
        context.coordinator.viewer?.show(happening?.picture, film: happening?.film, in: view)
        if isInView { context.coordinator.viewer?.settle(in: view) }
        context.coordinator.onDoorway = onDoorway
        context.coordinator.onLeave = onLeave
    }

    static func dismantleUIView(_ view: MTKView, coordinator: LookGestures) {
        coordinator.stop()
    }
}
