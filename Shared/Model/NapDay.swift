import Foundation

/// A day's naps. A sleep that begins in the evening or at night isn't one.
struct NapDay: Equatable, Identifiable, Sendable {
    /// What a strip of the day shows, in hours.
    static let hours = 6...20
    /// A sleep that begins from then on is the night's.
    private static let evening = 18

    /// From the first to the last of `hours`.
    let time: DateInterval
    /// Oldest first.
    let naps: [Nap]
    /// When the camera was away.
    let missing: [DateInterval]

    var id: Date { time.start }

    /// The last seven days, newest first.
    static func week(of log: NapLog, until now: Date, in calendar: Calendar = .current) -> [NapDay] {
        (0..<7).compactMap { ago in
            guard let day = calendar.date(byAdding: .day, value: -ago, to: now),
                  let start = calendar.date(bySettingHour: hours.lowerBound, minute: 0, second: 0, of: day),
                  let end = calendar.date(bySettingHour: hours.upperBound, minute: 0, second: 0, of: day)
            else { return nil }
            let time = DateInterval(start: start, end: end)
            let naps = log.naps.filter { nap in
                calendar.isDate(nap.asleep, inSameDayAs: day)
                    && (hours.lowerBound..<evening).contains(calendar.component(.hour, from: nap.asleep))
            }
            return NapDay(time: time, naps: naps, missing: log.missing(during: time, at: now))
        }
    }

    func total(at now: Date) -> TimeInterval {
        naps.reduce(0) { $0 + $1.length(at: now) }
    }

    /// Where something lies in the day, from 0 to 1.
    func place(of stretch: DateInterval) -> ClosedRange<Double> {
        func part(_ date: Date) -> Double { min(1, max(0, date.timeIntervalSince(time.start) / time.duration)) }
        return part(stretch.start)...part(stretch.end)
    }
}
