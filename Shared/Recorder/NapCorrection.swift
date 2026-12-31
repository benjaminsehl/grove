import Foundation

/// What a parent says about a nap, as the recorder takes it. Its times are milliseconds since 1970.
struct NapCorrection: Encodable, Equatable {
    let asleep, woke: Int
    /// Which time it is about: the nap as it was shown, or the new one.
    let from, to: Int
    /// There was no nap.
    let gone: Bool

    init(_ nap: Nap?, to time: DateInterval?, at now: Date) {
        func milliseconds(_ date: Date) -> Int { Int((date.timeIntervalSince1970 * 1000).rounded()) }
        let right = time ?? nap?.time(at: now) ?? DateInterval(start: now, duration: 0), shown = nap?.time(at: now) ?? right
        (from, to) = (milliseconds(shown.start), max(milliseconds(shown.end), milliseconds(shown.start) + 1))
        (asleep, woke) = (milliseconds(right.start), max(milliseconds(right.end), milliseconds(right.start) + 1))
        gone = time == nil
    }
}
