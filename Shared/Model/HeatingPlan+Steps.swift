import Foundation

extension HeatingPlan {
    /// One end of a stretch in which the plan asks for the same.
    struct Step: Equatable, Sendable {
        let time: Date
        let target: HeatingTarget
    }

    /// What it asks for between two moments, as pairs of a start and an end.
    func steps(from start: Date, to end: Date, weather: DayWeather?) -> [Step] {
        var steps: [Step] = []
        var midnight = Calendar.current.startOfDay(for: start)
        while midnight < end, let next = Calendar.current.date(byAdding: .day, value: 1, to: midnight) {
            for stretch in day(on: midnight, weather: weather)?.stretches ?? [] {
                let from = Date(minuteOfDay: stretch.minutes.lowerBound, on: midnight)
                let to = stretch.minutes.upperBound < 24 * 60 ? Date(minuteOfDay: stretch.minutes.upperBound, on: midnight) : next
                guard from < end, to > start else { continue }
                steps += [Step(time: max(from, start), target: stretch.target), Step(time: min(to, end), target: stretch.target)]
            }
            midnight = next
        }
        return steps
    }
}
