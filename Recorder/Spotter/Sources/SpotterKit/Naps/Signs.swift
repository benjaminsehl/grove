/// What a few seconds of a child's room tell about sleep. Only numbers: no picture or sound can be made from them.
public struct Signs: Codable, Equatable, Sendable {
    /// A person this tall is grown.
    public static let grownPerson = 0.8

    /// Unix ms.
    public var start, end: Int64
    /// How long something moved, in ms.
    public var moving: Int64 = 0
    /// The largest part of the picture that moved at once, and where its middle was.
    public var share = 0.0
    public var x = 0.0, y = 0.0
    /// How tall the tallest person looked, as a part of the picture. 0 when nobody was found.
    public var person = 0.0
    /// Where the middle of that person was. Nil in older notes.
    public var personX, personY: Double?
    /// How tall the tallest person looked who isn't grown. Nil in older notes.
    public var child: Double?
    /// How long the child was heard, crying or babbling, in ms.
    public var voice: Int64 = 0
    /// The loudest second, in dB below full.
    public var loudness = -120.0
    /// Whether there was sound at all. A camera can record without.
    public var hasSound = false

    public init(start: Int64, end: Int64) {
        (self.start, self.end) = (start, end)
    }

    public mutating func add(_ movement: Movement, for time: Int64) {
        moving += time
        if movement.share > share { (share, x, y) = (movement.share, movement.x, movement.y) }
    }
}
