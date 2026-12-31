import SwiftUI

/// Chooses how the first screen shows the house, by two pictures of it as it is now.
struct AnglePicker: View {
    @Environment(HouseStore.self) private var store
    @AppStorage("houseAngle") private var angle = HouseAngle.dollhouse

    var body: some View {
        if let house = store.house, let floor = house.picturedFloor(nil),
           let open = FloorScene.showing(floor, from: .dollhouse), let above = FloorScene.showing(floor, from: .above) {
            HStack(spacing: 12) {
                // Each picture is a little larger than its tile, so that the house fills it.
                tile(.dollhouse, "Open house") { picture(of: open, in: house, on: floor, spread: 1.2) }
                tile(.above, "From above") { picture(of: above, in: house, on: floor, spread: 1.5) }
            }
            .sensoryFeedback(.selection, trigger: angle)
        }
    }

    private func tile(_ choice: HouseAngle, _ name: String, @ViewBuilder picture: () -> some View) -> some View {
        let isChosen = angle == choice, shape = RoundedRectangle(cornerRadius: 24)
        return Button { angle = choice } label: {
            Color.backdrop
                .aspectRatio(0.9, contentMode: .fit)
                .overlay(content: picture)
                .clipShape(shape)
                .overlay {
                    shape.strokeBorder(
                        isChosen ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.12)), lineWidth: isChosen ? 3 : 1
                    )
                }
                .contentShape(shape)
                .animation(.smooth(duration: 0.2), value: isChosen)
        }
        .accessibilityLabel(name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    /// - Parameter spread: how much wider than its tile the picture is.
    private func picture(of scene: FloorScene, in house: House, on floor: Floor, spread: CGFloat) -> some View {
        GeometryReader { proxy in
            FloorPhoto(scene: scene, rooms: scene.rooms(in: house, on: floor), car: house.car, showsNames: false)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: proxy.size.width * spread)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
