import Foundation

extension HeatingPlan {
    /// The changes that count now, or nil when the plan has none for this kind of day.
    func day(on date: Date, weather: DayWeather?) -> Day? {
        guard let index = index(week: .of(date), weather: weather) else { return nil }
        var day = days[index]
        if let oneOff = oneOffs.first(where: { $0.date == Self.key(for: date) }) { day.changes = oneOff.changes }
        return day
    }
}

extension HeatingPlan.Week {
    /// Whether a day is a weekday or on the weekend.
    static func of(_ date: Date) -> Self {
        [1, 7].contains(Calendar.current.component(.weekday, from: date)) ? .weekends : .weekdays
    }
}

extension Date {
    /// Minutes since midnight.
    var minuteOfDay: Int {
        let time = Calendar.current.dateComponents([.hour, .minute], from: self)
        return (time.hour ?? 0) * 60 + (time.minute ?? 0)
    }

    /// Today at a minute of the day.
    init(minuteOfDay minute: Int, on day: Date = .now) {
        self = Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day) ?? day
    }
}
