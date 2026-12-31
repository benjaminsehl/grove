import CoreGraphics

/// How far a finger has moved the house, either through its floors or sideways. The direction it sets off in counts.
struct HouseDrag: Equatable {
    /// Pulling the house down shows the floor above, which counts as less than 0.
    private(set) var floors = 0.0
    private(set) var side: CGFloat = 0
    /// Nil until the finger moves.
    private(set) var goesSideways: Bool?

    mutating func follow(_ moved: CGSize, over storey: CGFloat) {
        let goesSideways = goesSideways ?? (abs(moved.width) > abs(moved.height))
        self.goesSideways = goesSideways
        if goesSideways {
            side = moved.width
        } else {
            floors = min(max(-moved.height / storey, -1), 1)
        }
    }
}
