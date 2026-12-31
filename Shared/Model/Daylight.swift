import Foundation

/// How much of the light is day, dusk and night. Together they are 1.
struct Daylight: Equatable {
    let day, dusk, night: Double

    /// Goes by the time of day alone, so today's sunrise and sunset also do for the days around it.
    init(at date: Date, sunrise: Date?, sunset: Date?, calendar: Calendar = .current) {
        func minutes(_ date: Date) -> Double { date.timeIntervalSince(calendar.startOfDay(for: date)) / 60 }
        let now = minutes(date), rise = sunrise.map(minutes) ?? 7 * 60, set = sunset.map(minutes) ?? 19 * 60
        let night = 1 - Self.ease(now, from: rise - 35, to: rise - 8) * (1 - Self.ease(now, from: set + 18, to: set + 63))
        day = Self.ease(now, from: rise, to: rise + 22) * (1 - Self.ease(now, from: set - 42, to: set - 7))
        self.night = night
        dusk = max(0, 1 - day - night)
    }

    private static func ease(_ x: Double, from start: Double, to end: Double) -> Double {
        let share = min(max((x - start) / (end - start), 0), 1)
        return share * share * (3 - 2 * share)
    }
}
