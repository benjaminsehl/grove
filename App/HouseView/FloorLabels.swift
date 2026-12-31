import SwiftUI

extension EnvironmentValues {
    /// How visible the names on a floor are. They leave while it moves.
    @Entry var floorLabels = 1.0
}

/// Hides what is written on a floor while the floor moves.
struct FloorLabels: ViewModifier {
    @Environment(\.floorLabels) private var visibility

    func body(content: Content) -> some View { content.opacity(visibility) }
}
