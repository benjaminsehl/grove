import Foundation

/// One sleep of a child, found by the recorder's Spotter or set right by a parent.
struct Nap: Equatable, Hashable, Identifiable, Sendable {
    let asleep: Date
    /// Nil while the child sleeps.
    let woke: Date?
    /// Without the times the child was awake in between.
    let slept: TimeInterval

    var id: Date { asleep }

    func time(at now: Date) -> DateInterval {
        DateInterval(start: asleep, end: max(asleep, woke ?? now))
    }

    func length(at now: Date) -> TimeInterval {
        woke == nil ? time(at: now).duration : slept
    }
}
