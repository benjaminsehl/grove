import Foundation

extension [DateInterval] {
    /// When the heat was on, from moments in order that each hold until the next one.
    init(heating moments: [(time: Date, isHeating: Bool)], from start: Date, to end: Date) {
        self = zip(moments, moments.dropFirst().map(\.time) + [end]).reduce(into: []) { runs, moment in
            let (since, until) = (Swift.max(moment.0.time, start), Swift.min(moment.1, end))
            guard moment.0.isHeating, since < until else { return }
            if let last = runs.last, last.end >= since {
                runs[runs.count - 1] = DateInterval(start: last.start, end: until)
            } else {
                runs.append(DateInterval(start: since, end: until))
            }
        }
    }
}
