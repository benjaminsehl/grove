import Foundation

/// The part of the timeline that someone cuts out to share.
struct ClipCut: Equatable {
    enum Edge { case start, end }

    private(set) var time: DateInterval

    private static let shortest: TimeInterval = 3
    /// Longer ones take too long to fetch and send.
    private static let longest: TimeInterval = 300

    /// Starts with the whole event at this moment, or else with half a minute around it.
    init(around date: Date, event: CameraEvent?, in recorded: ClosedRange<Date>) {
        let wanted = event.map { DateInterval(start: $0.time.start - 3, end: $0.time.end + 3) } ?? DateInterval(start: date - 15, duration: 30)
        let start = max(wanted.start, recorded.lowerBound)
        time = DateInterval(start: start, duration: min(max(min(wanted.end, recorded.upperBound).timeIntervalSince(start), Self.shortest), Self.longest))
    }

    /// Moves one edge, and never past the other.
    mutating func move(_ edge: Edge, to date: Date, in recorded: ClosedRange<Date>) {
        switch edge {
        case .start:
            let start = min(max(date, recorded.lowerBound, time.end - Self.longest), time.end - Self.shortest)
            time = DateInterval(start: start, end: time.end)
        case .end:
            let end = max(min(date, recorded.upperBound, time.start + Self.longest), time.start + Self.shortest)
            time = DateInterval(start: time.start, end: end)
        }
    }

    /// How many seconds a point has to be for the cut to fill most of the strip.
    func scale(in width: Double) -> Double { max(time.duration, 10) / max(width * 0.55, 1) }
}
