import Foundation

/// Where moments are on the strip under the cameras. The moment on screen is always in the middle.
struct TimelineScale: Equatable {
    let middle: Date
    let width: Double
    let secondsPerPoint: Double

    /// From less than a minute across the strip to about a day.
    static let limits = 0.1 ... 240.0

    private static let steps: [TimeInterval] = [5, 10, 30, 60, 300, 900, 1800, 3600, 3 * 3600, 6 * 3600, 12 * 3600, 24 * 3600]
    /// Leaves room for a mark's time.
    private static let closest = 84.0

    func position(of date: Date) -> Double {
        width / 2 + date.timeIntervalSince(middle) / secondsPerPoint
    }

    func date(at position: Double) -> Date {
        middle + (position - width / 2) * secondsPerPoint
    }

    static func limited(_ secondsPerPoint: Double) -> Double {
        min(max(secondsPerPoint, limits.lowerBound), limits.upperBound)
    }

    private var step: TimeInterval { Self.steps.first { $0 / secondsPerPoint >= Self.closest } ?? 24 * 3600 }
    var marksSeconds: Bool { step < 60 }

    /// Round times to mark, counted from the start of each day. They reach a little past both ends.
    func marks(in calendar: Calendar = .current) -> [Date] {
        let step = step
        let start = date(at: -Self.closest), end = date(at: width + Self.closest)
        var marks: [Date] = []
        var day = calendar.startOfDay(for: start)
        while day <= end, let next = calendar.date(byAdding: .day, value: 1, to: day) {
            // Only the part in view, or a close look at a few seconds would go through a whole day of them.
            let from = max(0, (start.timeIntervalSince(day) / step).rounded(.down) * step - 3600)
            let to = min(24 * 3600, end.timeIntervalSince(day) + 3600 + step)
            // By the clock, so that they stay round on the two days a year that aren't 24 hours long.
            marks += stride(from: (from / step).rounded(.up) * step, to: to, by: step).compactMap {
                let second = Int($0)
                return calendar.date(bySettingHour: second / 3600, minute: second / 60 % 60, second: second % 60, of: day)
            }
            day = next
        }
        return marks.filter { $0 >= start && $0 <= end }
    }

    /// The moments for the pictures along a filmstrip, and how wide each one is. They stay the same while the strip moves,
    /// and only change when it is pinched far enough.
    func pictures(about width: Double, within recorded: ClosedRange<Date>) -> (moments: [Date], width: Double) {
        let step = exp2(log2(width * secondsPerPoint).rounded(.up))
        let first = (date(at: 0).timeIntervalSince1970 / step).rounded(.down)
        let last = (date(at: self.width).timeIntervalSince1970 / step).rounded(.down)
        let moments = stride(from: first, through: last, by: 1).map { Date(timeIntervalSince1970: $0 * step) }
        return (moments.filter { $0 + step > recorded.lowerBound && $0 < recorded.upperBound }, step / secondsPerPoint)
    }
}
