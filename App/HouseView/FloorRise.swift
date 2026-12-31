import SwiftUI

/// Moves through the house from floor to floor. While it moves, the stage draws all of it. Without the stage, floors fade
/// into each other.
struct FloorRise: ViewModifier, Animatable {
    /// How many floors above the one in view this one is. Below 0 it is under it.
    var height: Double
    let isStaged: Bool
    /// Whether the floor in view has its own pictures. Until then the stage also shows it at rest.
    let isLoaded: Bool

    nonisolated var animatableData: Double {
        get { height }
        set { height = newValue }
    }

    func body(content: Content) -> some View {
        content
            .environment(\.floorLabels, Self.labels(at: height))
            .environment(\.isFloorOnStage, isStaged && (height != height.rounded() || !isLoaded))
            .opacity(Self.opacity(at: height, isStaged: isStaged))
    }

    nonisolated static func opacity(at height: Double, isStaged: Bool) -> Double {
        if abs(height) >= 1 { return 0 }
        if isStaged || height == 0 { return 1 }
        // The lower one is solid for most of the way, so nothing shows through both.
        return height > 0 ? 1 - height : min((1 + height) / 0.2, 1)
    }

    /// Names only show on a floor that is in place.
    nonisolated static func labels(at height: Double) -> Double { max(1 - abs(height) / 0.06, 0) }
}
