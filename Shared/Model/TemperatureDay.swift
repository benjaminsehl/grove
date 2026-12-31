import Foundation

/// A day's temperatures at even steps, ready to draw. Devices report only changes, so each reading is held until the
/// next one, and a flat hour stays flat.
struct TemperatureDay: Equatable {
    struct Point: Equatable {
        let time: Date
        let degrees: Double
        /// Counts up each time the device drops out, so that a line isn't drawn across the gap.
        let stretch: Int
    }

    private static let step: TimeInterval = 10 * 60
    /// Without this, a change of a tenth of a degree would look like a cliff.
    private static let smallestSpan = 3.0

    let points: [Point]

    /// Readings are in the order they were measured.
    init(_ readings: [TemperatureReading], from start: Date, to end: Date) {
        var points: [Point] = []
        var stretch = 0
        var next = 0
        var degrees: Double?
        for time in Array(stride(from: start, to: end, by: Self.step)) + [end] {
            while next < readings.count, readings[next].time <= time {
                degrees = readings[next].degrees
                next += 1
            }
            if let degrees {
                points.append(Point(time: time, degrees: degrees, stretch: stretch))
            } else if points.last?.stretch == stretch {
                stretch += 1
            }
        }
        self.points = points
    }

    /// The coldest and warmest, or nil when nothing was measured.
    var extremes: ClosedRange<Double>? {
        let degrees = points.map(\.degrees)
        guard let low = degrees.min(), let high = degrees.max() else { return nil }
        return low...high
    }

    /// The temperatures to draw between, with some room above and below. `others` have to fit in as well.
    func scale(with others: [Double] = []) -> ClosedRange<Double> {
        let degrees = points.map(\.degrees) + others
        guard let low = degrees.min(), let high = degrees.max() else { return 0...Self.smallestSpan }
        let middle = (low + high) / 2
        let half = max(high - low + 1, Self.smallestSpan) / 2
        return (middle - half)...(middle + half)
    }

    func point(nearest time: Date) -> Point? {
        points.min { abs($0.time.timeIntervalSince(time)) < abs($1.time.timeIntervalSince(time)) }
    }
}
