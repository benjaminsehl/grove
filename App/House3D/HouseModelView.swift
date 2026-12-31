import MetalKit
import SwiftUI

/// The house in 3D. It draws again only when something about it changes.
struct HouseModelView: UIViewRepresentable {
    let kit: HouseModelKit
    let orbit: HouseOrbit
    let daylight: Daylight
    let parking: HouseModelRenderer.Parking?

    func makeCoordinator() -> HouseModelRenderer {
        HouseModelRenderer(kit: kit, orbit: orbit, daylight: daylight, parking: parking)
    }

    func makeUIView(context: Context) -> MTKView { context.coordinator.makeView() }

    func updateUIView(_ view: MTKView, context: Context) {
        // Reading the orbit here brings it back when a finger moves that.
        _ = (orbit.turn, orbit.height, orbit.distance, orbit.isHeld, orbit.goal)
        context.coordinator.daylight = daylight
        context.coordinator.parking = parking
        context.coordinator.show(Color.backdrop.resolve(in: context.environment), behind: view)
        if view.isPaused { view.setNeedsDisplay() }
    }
}
