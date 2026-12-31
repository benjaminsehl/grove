/// What changed between two pictures of a camera, for any camera. The size of its pictures doesn't tell when it always
/// sends the same amount.
public struct Movement: Equatable, Sendable {
    /// How much of the picture changed, from 0 to 1.
    public let share: Double
    /// The middle of it, as parts of the picture.
    public let x, y: Double

    /// Brightness from 0 to 255. The noise of a dark picture is well below this once a cell's pixels are averaged.
    private static let least: Float = 5
    /// More than this at once is a lamp, or the camera changing to its night picture.
    private static let most = 0.7

    /// Nil when nothing moved.
    public init?(from old: GreyPicture, to new: GreyPicture) {
        guard old.cells.count == new.cells.count else { return nil }
        let changes = zip(old.cells, new.cells).map { $1 - $0 }
        // When a cloud passes, everything changes alike.
        let common = changes.sorted()[changes.count / 2]
        let moving = changes.indices.filter { abs(changes[$0] - common) > Self.least }
        let share = Double(moving.count) / Double(changes.count)
        guard !moving.isEmpty, share < Self.most else { return nil }
        self.share = share
        let (columns, count) = (GreyPicture.columns, Double(moving.count))
        x = moving.reduce(0) { $0 + Double($1 % columns) + 0.5 } / count / Double(columns)
        y = moving.reduce(0) { $0 + Double($1 / columns) + 0.5 } / count / Double(GreyPicture.rows)
    }
}

/// A picture's brightness in a few large cells.
public struct GreyPicture: Equatable, Sendable {
    public static let columns = 64, rows = 36
    /// Row by row from the top.
    public let cells: [Float]

    public init(cells: [Float]) {
        precondition(cells.count == Self.columns * Self.rows)
        self.cells = cells
    }
}
