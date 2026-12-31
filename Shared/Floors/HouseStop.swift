import CoreGraphics

/// A place the Watch's Crown stops at on its way up through the house: a room, or a floor without a picture.
struct HouseStop: Equatable, Sendable {
    /// Where the floor is in the list, which runs from the top of the house down.
    let floor: Int
    let space: FloorScene.Space.ID?

    /// All of them, from the lowest floor up. On each floor they are a short walk that starts at the front of the house.
    static func all(on floors: [Floor]) -> [HouseStop] {
        floors.indices.reversed().flatMap { index in
            let scene = FloorScene.showing(floors[index])
            let stops = walk(through: scene?.spaces ?? [], in: scene?.size ?? .zero).map { HouseStop(floor: index, space: $0.id) }
            return stops.isEmpty ? [HouseStop(floor: index, space: nil)] : stops
        }
    }

    /// Puts rooms in an order that goes to a neighbour each time, instead of back and forth across the house. It starts from
    /// the bottom of the picture up, and turns parts of the walk around for as long as that makes it shorter.
    static func walk(through spaces: [FloorScene.Space], in size: CGSize) -> [FloorScene.Space] {
        var walk = spaces.sorted { $0.label.y > $1.label.y }
        while let shorter = shortcut(in: walk, size) { walk = shorter }
        return walk
    }

    private static func shortcut(in walk: [FloorScene.Space], _ size: CGSize) -> [FloorScene.Space]? {
        let length = self.length(of: walk, size)
        for start in walk.indices.dropFirst() {
            for end in walk.indices.dropFirst(start + 1) {
                var turned = walk
                turned[start...end].reverse()
                if self.length(of: turned, size) < length - 0.01 { return turned }
            }
        }
        return nil
    }

    private static func length(of walk: [FloorScene.Space], _ size: CGSize) -> CGFloat {
        zip(walk, walk.dropFirst()).reduce(0) { sum, pair in
            sum + hypot((pair.1.label.x - pair.0.label.x) * size.width, (pair.1.label.y - pair.0.label.y) * size.height)
        }
    }
}
