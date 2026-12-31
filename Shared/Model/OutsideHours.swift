import Foundation

/// How cold and cloudy it was outside, and will be, hour by hour.
struct OutsideHours: Equatable, Sendable {
    struct Hour: Equatable, Sendable {
        let time: Date
        let degrees: Double
        /// From 0 for a clear sky to 1.
        var clouds = 0.6
    }

    /// Fewer hours than this don't tell what kind of day it is.
    private static let mostOfADay = 12

    private let hours: [Hour]
    private let latitude, longitude: Double

    init(_ hours: [Hour], latitude: Double, longitude: Double) {
        self.hours = hours.sorted { $0.time < $1.time }
        self.latitude = latitude
        self.longitude = longitude
    }

    /// The hour at a time, or somewhere between the two around it.
    func hour(at time: Date) -> Hour? {
        var low = 0
        var high = hours.count
        while low < high {
            let middle = (low + high) / 2
            if hours[middle].time <= time { low = middle + 1 } else { high = middle }
        }
        guard low > 0, low < hours.count else { return low == 0 ? hours.first : hours.last }
        let before = hours[low - 1]
        let after = hours[low]
        let share = time.timeIntervalSince(before.time) / after.time.timeIntervalSince(before.time)
        return Hour(
            time: time, degrees: before.degrees + share * (after.degrees - before.degrees),
            clouds: before.clouds + share * (after.clouds - before.clouds)
        )
    }

    /// What kind of day a date will be.
    func weather(on date: Date) -> DayWeather? {
        let degrees = hours.filter { Calendar.current.isDate($0.time, inSameDayAs: date) }.map(\.degrees)
        guard degrees.count >= Self.mostOfADay, let low = degrees.min(), let high = degrees.max() else { return nil }
        return DayWeather(high: high, low: low)
    }

    /// How much the sun warms the house, from 0 at night to 1 for a high sun in a clear sky.
    func sun(at time: Date) -> Double {
        guard let clouds = hour(at: time)?.clouds else { return 0 }
        let clear = 1 - 0.75 * clouds * clouds * clouds
        return max(0, height(at: time)) * clear
    }

    /// The sine of the sun's height above the horizon, good to about a degree.
    private func height(at time: Date) -> Double {
        let radians = Double.pi / 180
        let days = (time.timeIntervalSince1970 - 946_728_000) / 86400
        let anomaly = (357.528 + 0.9856003 * days) * radians
        let place = (280.46 + 0.9856474 * days + 1.915 * sin(anomaly) + 0.02 * sin(2 * anomaly)) * radians
        let tilt = 23.439 * radians
        let declination = asin(sin(tilt) * sin(place))
        let ascension = atan2(cos(tilt) * sin(place), cos(place))
        let turn = ((18.697374558 + 24.06570982441908 * days) * 15 + longitude) * radians
        return sin(latitude * radians) * sin(declination)
            + cos(latitude * radians) * cos(declination) * cos(turn - ascension)
    }
}
