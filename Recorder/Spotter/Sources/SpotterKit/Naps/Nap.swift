/// One sleep. Times are Unix ms.
public struct Nap: Codable, Equatable, Sendable {
    public enum Ending: String, Codable, Sendable {
        /// The child woke by themselves.
        case alone
        /// Someone came in. The child may have been awake already or been woken.
        case visit
        /// The camera was away.
        case unknown
    }

    /// When the child was left alone in bed.
    public var down: Int64
    public var asleep: Int64
    /// Nil while the child sleeps.
    public var woke: Int64?
    public var ending: Ending?
    /// How long the child slept until now, without the times the child was awake in between, in ms.
    public var slept: Int64
}
