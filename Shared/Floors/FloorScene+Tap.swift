import CoreGraphics

extension FloorScene {
    /// How far around a room a tap still counts for it, in points. Many rooms are smaller than a fingertip on a Watch.
    private static let reach: CGFloat = 22

    /// The room that a tap on a picture of the given size is in, or else the nearest one.
    func room(at point: CGPoint, in size: CGSize) -> Space.ID? { space(at: point, in: size)?.id }

    func space(at point: CGPoint, in size: CGSize) -> Space? {
        spaces.map { (space: $0, away: $0.distance(to: point, in: size)) }
            .filter { $0.away <= Self.reach }
            .min { $0.away < $1.away }?
            .space
    }
}

private extension FloorScene.Space {
    /// How far a point is outside the room, or below zero how deep inside, on a picture of the given size.
    func distance(to point: CGPoint, in size: CGSize) -> CGFloat {
        let scaled = outlines.map { $0.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) } }
        let edge = scaled.flatMap { $0.edges }.map { point.distance(toLineFrom: $0.0, to: $0.1) }.min() ?? .infinity
        return scaled.contains { $0.surrounds(point) } ? -edge : edge
    }
}

private extension [CGPoint] {
    var edges: [(CGPoint, CGPoint)] { zip(self, dropFirst() + prefix(1)).map { ($0, $1) } }

    func surrounds(_ point: CGPoint) -> Bool {
        let crossings = edges.count { start, end in
            guard (start.y > point.y) != (end.y > point.y) else { return false }
            return point.x < start.x + (point.y - start.y) / (end.y - start.y) * (end.x - start.x)
        }
        return !crossings.isMultiple(of: 2)
    }
}

private extension CGPoint {
    func distance(toLineFrom start: CGPoint, to end: CGPoint) -> CGFloat {
        let line = CGVector(dx: end.x - start.x, dy: end.y - start.y)
        let length = line.dx * line.dx + line.dy * line.dy
        let share = length == 0 ? 0 : ((x - start.x) * line.dx + (y - start.y) * line.dy) / length
        let along = min(max(share, 0), 1)
        return hypot(x - start.x - along * line.dx, y - start.y - along * line.dy)
    }
}
