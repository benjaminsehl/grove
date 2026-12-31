/// Counts the clicks of a Watch's Crown, whatever value it started from.
///
/// The Crown keeps moving for a moment after a finger lets go, until it rests on a whole number. So its value is only read,
/// never set, and a click counts once it is nearly there. Halfway it could still fall back.
struct CrownSteps {
    private var rest = 0.0

    /// How many clicks up, or below zero down, a new value is from the last one that counted.
    mutating func count(to value: Double) -> Int {
        guard abs(value - rest) >= 0.75 else { return 0 }
        defer { rest = value.rounded() }
        return Int(value.rounded() - rest)
    }
}
