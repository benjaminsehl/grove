import Foundation

extension HeatingPlan {
    /// What is next, such as "18.5° at 9:30 PM", or "21° tomorrow by 6 AM" when the heat starts early. A heater that is off already has nothing new in turning off.
    func next(after date: Date, weather: DayWeather?, isOff: Bool = false) -> String? {
        guard let today = day(on: date, weather: weather), today.changes.count > 1 else { return nil }
        func isNews(_ change: Change) -> Bool { !isOff || change.target != .off }
        func time(_ change: Change, _ day: Day) -> String {
            "\(warmUp != nil && day.isWarmer(change) ? "by" : "at") \(change.minute.timeOfDay)"
        }
        if let change = today.changes.first(where: { $0.minute > date.minuteOfDay && isNews($0) }) {
            return "\(change.target.text(on: weather)) \(time(change, today))"
        }
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: date).flatMap { day(on: $0, weather: weather) }
        guard let tomorrow, let change = tomorrow.changes.first(where: isNews) else { return nil }
        return "\(change.target.text(on: weather)) tomorrow \(time(change, tomorrow))"
    }
}

extension HeatingTarget {
    /// The temperature that matters: the warm one, or on a hot day the cool one.
    func shown(on weather: DayWeather?) -> Double? {
        weather == .hot ? coolTo ?? warmTo : warmTo
    }

    /// Both temperatures, such as "20° to 26°".
    var whole: String {
        let all = [warmTo, coolTo].compactMap { $0?.degrees }
        return all.isEmpty ? "Off" : all.joined(separator: " to ")
    }

    func text(on weather: DayWeather?) -> String {
        shown(on: weather)?.degrees ?? "Off"
    }
}

extension DayWeather {
    var name: String {
        switch self {
        case .cold: "Cold days"
        case .mild: "Mild days"
        case .hot: "Hot days"
        }
    }

    /// Which days these are, from the day's forecast.
    var meaning: String {
        switch self {
        case .cold: "When it stays under \(Self.coldHigh.degrees), or drops below \(Self.coldLow.degrees)."
        case .mild: "When it is neither cold nor hot."
        case .hot: "When it reaches \(Self.hotHigh.degrees) or more."
        }
    }
}

extension HeatingPlan.Week {
    var name: String {
        switch self {
        case .all: "Every day"
        case .weekdays: "Weekdays"
        case .weekends: "Weekends"
        }
    }
}

extension Int {
    /// A minute of the day such as "9 PM" or "9:30 PM".
    var timeOfDay: String {
        let time = Date(minuteOfDay: self)
        return self % 60 == 0 ? time.formatted(.dateTime.hour()) : time.formatted(date: .omitted, time: .shortened)
    }
}
