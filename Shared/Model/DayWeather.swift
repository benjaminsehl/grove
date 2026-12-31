/// What kind of day it is outside, from the day's forecast.
enum DayWeather: String, Codable, CaseIterable, Sendable {
    case cold, mild, hot

    /// A day that reaches this is hot.
    static let hotHigh = 24.0
    /// A day that stays below this is cold, and so is one that drops below `coldLow`.
    static let coldHigh = 13.0
    static let coldLow = 2.0

    init(high: Double, low: Double) {
        self = if high >= Self.hotHigh { .hot } else if high < Self.coldHigh || low < Self.coldLow { .cold } else { .mild }
    }
}
