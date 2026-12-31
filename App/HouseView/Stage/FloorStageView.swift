import SwiftUI

/// The whole house while it changes floors, drawn in one go. Hidden while a floor is in place, but already drawn.
struct FloorStageView: View, Animatable {
    var position: Double
    let stage: FloorStage
    let floors: [FloorScenes]
    /// The frame that all floors share, in metres.
    let house: CGRect
    /// Whether it also has to show the floor that is in place.
    let fillsIn: Bool

    nonisolated var animatableData: Double {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        if let kit = stage.kit {
            let isMoving = position != position.rounded()
            GeometryReader { proxy in
                FloorCanvas(
                    kit: kit, sheets: FloorSheet.sheets(at: position, of: floors, from: stage.prints, house: house, in: proxy.size),
                    isMoving: isMoving
                )
            }
            .aspectRatio(house.width / house.height, contentMode: .fit)
            .opacity(isMoving || fillsIn ? 1 : 0)
            .animation(nil, value: isMoving || fillsIn)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
