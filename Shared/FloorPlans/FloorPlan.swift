import CoreGraphics

/// The shape of one floor, seen from above. Measured in feet, with the back of the house at the top.
struct FloorPlan: Equatable, Sendable {
    typealias Outline = [CGPoint]

    /// A room, or a part of the yard. It can have several outlines when it isn't one simple shape.
    struct Space: Equatable, Sendable {
        let name: String
        let outlines: [Outline]
    }

    let spaces: [Space]
    /// Walls, or whole buildings when the plan shows the yard.
    let walls: [CGRect]
    let windows: [CGRect]
    /// Beds, paths and other ground around the house.
    let ground: [Outline]

    var bounds: CGRect {
        CGRect(around: (spaces.flatMap(\.outlines) + ground).joined()).union(CGRect(around: walls.flatMap(\.corners)))
    }

    /// The drawn space for a room. The names don't always agree: the plan's "Primary Bedroom" is "Bedroom" in
    /// Home Assistant, and its "Landing" is "Basement Landing". The longer name may add words at the front.
    func space(for room: Room) -> Space? {
        let name = Self.words(room.name)
        return spaces.first { Self.words($0.name) == name }
            ?? spaces.first { Self.words($0.name).ends(with: name) || name.ends(with: Self.words($0.name)) }
    }

    private static func words(_ name: String) -> [Substring] {
        name.lowercased().replacing("’", with: "'").split(separator: " ")
    }
}

extension CGRect {
    var corners: [CGPoint] {
        [
            CGPoint(x: minX, y: minY), CGPoint(x: maxX, y: minY),
            CGPoint(x: maxX, y: maxY), CGPoint(x: minX, y: maxY),
        ]
    }

    init(around points: some Sequence<CGPoint>) {
        self = points.reduce(.null) { $0.union(CGRect(origin: $1, size: .zero)) }
    }
}

private extension Array where Element: Equatable {
    func ends(with suffix: Self) -> Bool {
        !suffix.isEmpty && self.suffix(suffix.count).elementsEqual(suffix)
    }
}
