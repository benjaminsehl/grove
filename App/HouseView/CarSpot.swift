import SwiftUI

/// The part of a floor's picture that stands for the car in the garage. A tap opens its page.
struct CarSpot: View {
    let car: Car
    /// Where it is, from 0 to 1 across the picture.
    let frame: CGRect
    /// The size of the whole picture.
    let size: CGSize
    let onOpen: () -> Void
    @State private var openings = 0

    var body: some View {
        let place = frame.applying(CGAffineTransform(scaleX: size.width, y: size.height))
        Color.clear
            .contentShape(.rect)
            .modifier(RoomPress(onTap: open, onHold: open))
            .sensoryFeedback(.impact, trigger: openings)
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(car.name)
            .accessibilityValue(car.charge(at: .now))
            .accessibilityAction(.default, open)
            .frame(width: place.width, height: place.height)
            .position(x: place.midX, y: place.midY)
    }

    private func open() {
        openings += 1
        onOpen()
    }
}
