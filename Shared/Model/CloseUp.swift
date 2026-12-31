import Foundation

/// How much closer to show a camera's picture to keep someone in view, and around which point.
struct CloseUp: Equatable {
    var scale = 1.0
    /// As parts of the picture from its top left.
    var middle = CGPoint(x: 0.5, y: 0.5)

    private static let closest = 2.5
    /// How much of the picture someone may fill.
    private static let share = 0.6

    /// Of a path at a moment. Between two sightings it is on its way from one to the other.
    init?(of path: [Sighting], at date: Date) {
        guard let next = path.first(where: { $0.time >= date }) ?? path.last else { return nil }
        let last = path.last { $0.time <= date } ?? next
        let length = next.time.timeIntervalSince(last.time)
        let part = length > 0 ? date.timeIntervalSince(last.time) / length : 0
        func between(_ edge: (CGRect) -> CGFloat) -> CGFloat { edge(last.box) + (edge(next.box) - edge(last.box)) * part }
        scale = min(max(Self.share / max(between(\.width), between(\.height), 0.01), 1), Self.closest)
        middle = CGPoint(x: between(\.midX), y: between(\.midY))
    }

    /// The whole picture.
    init() {}

    /// How far to move a picture of this size once it is scaled, so that its edges stay outside.
    func offset(in size: CGSize) -> CGSize {
        func shift(_ middle: CGFloat, _ length: CGFloat) -> CGFloat {
            let room = (scale - 1) / 2
            return min(max((0.5 - middle) * scale, -room), room) * length
        }
        return CGSize(width: shift(middle.x, size.width), height: shift(middle.y, size.height))
    }
}
