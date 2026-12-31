import CoreGraphics

/// Turns a finger on the remote's trackpad into the button presses that a remote knows. Every stretch of a swipe is a
/// press, and so is a tap: near an edge it goes that way, in the middle it selects.
struct TouchSteps {
    private static let stretch = 44.0
    /// How much of the way to the edge counts as the middle.
    private static let middle = 0.6

    private var last: CGPoint
    private var hasMoved = false

    init(at point: CGPoint) {
        last = point
    }

    mutating func move(to point: CGPoint) -> RemoteButton? {
        let across = point.x - last.x, down = point.y - last.y
        guard max(abs(across), abs(down)) >= Self.stretch else { return nil }
        last = point
        hasMoved = true
        return Self.direction(across, down)
    }

    /// What lifting the finger presses, if it was a tap.
    func end(at point: CGPoint, in size: CGSize) -> RemoteButton? {
        guard !hasMoved, size.width > 0, size.height > 0 else { return nil }
        let across = point.x / size.width * 2 - 1, down = point.y / size.height * 2 - 1
        return max(abs(across), abs(down)) < Self.middle ? .select : Self.direction(across, down)
    }

    private static func direction(_ across: CGFloat, _ down: CGFloat) -> RemoteButton {
        if abs(across) > abs(down) { return across > 0 ? .right : .left }
        return down > 0 ? .down : .up
    }
}
