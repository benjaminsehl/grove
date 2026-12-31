import Foundation

/// The sleeps that were found, and when there was video to find them in.
struct NapLog: Equatable, Sendable {
    /// Oldest first.
    var naps: [Nap] = []
    /// Oldest first.
    var recorded: [DateInterval] = []

    /// When nobody can know, because the camera was away for more than ten minutes. The future isn't part of it.
    func missing(during time: DateInterval, at now: Date) -> [DateInterval] {
        let end = min(time.end, now)
        var missing: [DateInterval] = [], last = time.start
        func close(at date: Date) {
            if date.timeIntervalSince(last) > 600 { missing.append(DateInterval(start: last, end: date)) }
        }
        for stretch in recorded where stretch.end > last && stretch.start < end {
            close(at: stretch.start)
            last = stretch.end
        }
        close(at: end)
        return missing
    }
}
