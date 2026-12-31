import SwiftUI

/// The picture of a dark floor, with each room's light added on top.
struct LitFloor: View {
    let scene: FloorScene
    let photos: [URL: UIImage]
    let rooms: [FloorScene.Space.ID: Room]
    let car: Car?
    let size: CGSize
    @Environment(\.darkness) private var darkness

    var body: some View {
        ZStack {
            if let base = photos[scene.base] {
                ZStack {
                    Image(uiImage: base).resizable()
                    parkedCar
                    if let darkness { Color.nightfall.opacity(Nightfall.shade * darkness) }
                    chargingLight
                    ForEach(scene.spaces, content: lights)
                }
                .compositingGroup()
                // Added light makes its whole rectangle solid. This leaves only the floor, so the next one shows around it.
                .mask { Image(uiImage: base).resizable() }
            }
        }
        .animation(.smooth, value: rooms)
        .animation(.smooth, value: darkness)
        .animation(.smooth, value: car?.isInGarage)
        .animation(.smooth, value: car?.charging)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var parkedCar: some View {
        if let parked = scene.car, let car, car.isInGarage {
            layer(parked.file, parked.frame).transition(.opacity)
        }
    }

    @ViewBuilder
    private var chargingLight: some View {
        if let parked = scene.car, let car, car.isInGarage {
            layer(parked.charging.file, parked.charging.frame)
                .opacity(car.charging == .charging ? 1 : 0)
                .blendMode(.plusLighter)
                .transition(.opacity)
        }
    }

    private func lights(of space: FloorScene.Space) -> some View {
        ForEach(space.glows ?? [], id: \.file) { glow in
            let light = space.light(of: glow, in: rooms[space.id])
            layer(glow.file, glow.frame)
                .colorMultiply(Color(red: light.color.x, green: light.color.y, blue: light.color.z))
                .opacity(light.level * Nightfall.lampShare(in: darkness))
                .blendMode(.plusLighter)
        }
    }

    /// A picture of only a part of the floor, in its place.
    @ViewBuilder
    private func layer(_ file: String, _ part: CGRect) -> some View {
        if let photo = photos[scene.url(of: file)] {
            let frame = part.applying(CGAffineTransform(scaleX: size.width, y: size.height))
            Image(uiImage: photo).resizable()
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)
        }
    }
}
