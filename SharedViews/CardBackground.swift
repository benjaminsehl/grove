import SwiftUI

extension EnvironmentValues {
    /// Whether cards lie on the drawer, and need a shade that stands out from it.
    @Entry var cardsLieOnCard = false
}

/// The card behind a control.
struct CardBackground<Shape: SwiftUI.Shape>: ViewModifier {
    let shape: Shape
    @Environment(\.cardsLieOnCard) private var liesOnCard

    func body(content: Content) -> some View {
        content.background(liesOnCard ? Color.raisedCard : .card, in: shape)
    }
}
