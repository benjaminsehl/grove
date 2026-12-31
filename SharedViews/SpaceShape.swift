import SwiftUI

/// The outline of a room in a floor's picture. It can't be seen, only tapped.
struct SpaceShape: View {
    let space: FloorScene.Space

    var body: some View {
        Color.clear.contentShape(PlanShape(space.outlines, in: CGRect(around: space.outlines.joined())))
    }
}

extension View {
    /// Puts a view exactly over a room in a picture of the given size.
    func placed(over space: FloorScene.Space, in size: CGSize) -> some View {
        let frame = CGRect(around: space.outlines.joined()).applying(CGAffineTransform(scaleX: size.width, y: size.height))
        return self.frame(width: frame.width, height: frame.height).position(x: frame.midX, y: frame.midY)
    }
}
