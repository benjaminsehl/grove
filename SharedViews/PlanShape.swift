import SwiftUI

/// Draws outlines measured in feet, scaled so that `bounds` fills the frame.
struct PlanShape: Shape {
    let outlines: [FloorPlan.Outline]
    let bounds: CGRect

    init(_ outlines: [FloorPlan.Outline], in bounds: CGRect) {
        self.outlines = outlines
        self.bounds = bounds
    }

    init(_ boxes: [CGRect], in bounds: CGRect) {
        self.init(boxes.map(\.corners), in: bounds)
    }

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        for outline in outlines {
            path.addLines(outline)
            path.closeSubpath()
        }
        return path.applying(
            CGAffineTransform(translationX: rect.minX, y: rect.minY)
                .scaledBy(x: rect.width / bounds.width, y: rect.height / bounds.height)
                .translatedBy(x: -bounds.minX, y: -bounds.minY)
        )
    }
}
