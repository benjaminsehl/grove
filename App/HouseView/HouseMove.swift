import CoreGraphics

/// Where the house is: the floor in view, how far it has gone sideways, and what a finger adds to both. It is one value,
/// so letting go moves the house on from where the finger left it. Two would show the old floor again in between.
struct HouseMove: Equatable {
    /// Counted from the top.
    var floor: Int
    private(set) var side: CGFloat = 0
    private var drag = HouseDrag()

    init(floor: Int) { self.floor = floor }

    var isHeld: Bool { drag != HouseDrag() }

    /// The floor in view, with the part of the way to the next one that the finger has gone.
    func position(among floors: Int) -> Double { min(max(Double(floor) + drag.floors, 0), Double(max(floors - 1, 0))) }

    /// - Parameter room: how far the house can go to either side before its edge shows.
    func side(in room: CGFloat) -> CGFloat { min(max(side + drag.side, -room), room) }

    /// - Parameter storey: how far a finger goes from one floor to the next.
    mutating func follow(_ moved: CGSize, over storey: CGFloat) { drag.follow(moved, over: storey) }

    /// - Parameter end: where the finger was heading. Nil goes back to where it started.
    mutating func letGo(toward end: CGSize?, over storey: CGFloat, among floors: Int, room: CGFloat) {
        if let end, let goesSideways = drag.goesSideways {
            if goesSideways {
                side = min(max(side + end.width, -room), room)
            } else if abs(end.height) > storey * 0.4 {
                floor = min(max(floor + (end.height < 0 ? 1 : -1), 0), max(floors - 1, 0))
            }
        }
        drag = HouseDrag()
    }
}
