import CoreGraphics

/// A picture on its way from floor to floor. A floor grows on top of the one below: that one's walls come up to full
/// height, then the floor lies down on them from the back to the front, and then its own walls and furniture rise.
struct FloorSheet: Equatable {
    /// How a picture changes along the way.
    enum Step {
        /// The walls of the floor below reach up to the one that is coming.
        case reachesUp
        /// The ground around the floor below falls into the light of the taller house.
        case givesWay
        /// The bare floor lies down.
        case arrives
        case rises

        /// Whether it has to know how high everything is.
        var followsWalls: Bool { self == .reachesUp || self == .rises }
    }

    let step: Step
    let print: FloorPrint
    let rise: FloorScene.Rise
    /// How far the upper floor has come, from 0 to 1.
    let share: Double
    /// Where the picture goes, in points.
    let frame: CGRect

    static func == (one: Self, other: Self) -> Bool {
        one.step == other.step && one.print === other.print && one.share == other.share && one.frame == other.frame
    }
}

extension FloorSheet {
    /// The two floors to draw at a place between them, by their index from the top, and how far the upper one has come.
    static func pair(at position: Double, of count: Int) -> (upper: Int, share: Double)? {
        guard count > 1 else { return nil }
        let upper = min(max(Int(position.rounded(.down)), 0), count - 2)
        return (upper, min(max(1 - (position - Double(upper)), 0), 1))
    }

    /// Every picture of a moment, from the back to the front. Empty if one is missing.
    static func sheets(
        at position: Double, of floors: [FloorScenes], from prints: [FloorPrint], house: CGRect, in size: CGSize
    ) -> [FloorSheet] {
        guard let (index, share) = pair(at: position, of: floors.count), let rise = floors[index].open?.scene.rise else { return [] }
        let upper = floors[index], lower = floors[index + 1]
        let steps: [(FloorScenes.Match?, Step)] = [
            (lower.open, .reachesUp), (upper.ground, .givesWay), (lower.closed, .rises), (upper.bare, .arrives), (upper.open, .rises),
        ]
        var sheets: [FloorSheet] = []
        for (match, step) in steps {
            guard let match else { continue }
            guard let print = prints.first(where: { $0.look.scene.folder == match.scene.folder }) else { return [] }
            sheets.append(FloorSheet(step: step, print: print, rise: rise, share: share, frame: match.scene.frame(in: house, of: size)))
        }
        return sheets
    }
}
