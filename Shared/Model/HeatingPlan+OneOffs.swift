import Foundation

extension HeatingPlan {
    /// The same change on this many dates becomes the usual.
    private static let habit = 3
    /// Changes at most this many minutes apart are the same one.
    private static let closeEnough = 15
    private static let mostCorrections = 12

    /// One of the plan's times on the date that it comes next.
    struct Upcoming: Hashable, Sendable {
        let change: Change
        let date: Date
    }

    /// A date the way the plan keeps it.
    static func key(for date: Date) -> String {
        date.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
    }

    /// The times of the next 24 hours by the clock, each with the date it comes next.
    func upcoming(after now: Date, weather: DayWeather?) -> [Upcoming] {
        guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now) else { return [] }
        let today = (day(on: now, weather: weather)?.changes ?? []).filter { $0.minute > now.minuteOfDay }
        let later = (day(on: tomorrow, weather: weather)?.changes ?? []).filter { $0.minute <= now.minuteOfDay }
        return later.map { Upcoming(change: $0, date: tomorrow) } + today.map { Upcoming(change: $0, date: now) }
    }

    /// Changes one of a date's times, on that date only.
    mutating func set(_ change: Change, replacing old: Change, only date: Date, weather: DayWeather?) {
        guard let index = index(week: .of(date), weather: weather), var day = day(on: date, weather: weather),
              day.changes.contains(old)
        else { return }
        let key = Self.key(for: date)
        let usual = usual(for: old, on: date, day: index, weather: weather)
        day.set(change, replacing: old)
        keep(day.changes, on: date)
        if day.changes == days[index].changes { oneOffs.removeAll { $0.date == key } }
        corrections.removeAll { $0.date == key && $0.usual == usual }
        guard change != usual else { return }
        corrections = Array((corrections + [Correction(date: key, usual: usual, wanted: change)]).suffix(Self.mostCorrections))
        adopt(change, for: usual, day: index)
    }

    /// Changes one of a date's times for good.
    mutating func set(_ change: Change, replacing old: Change, from date: Date, weather: DayWeather?) {
        guard let index = index(week: .of(date), weather: weather) else { return }
        let usual = usual(for: old, on: date, day: index, weather: weather)
        days[index].set(change, replacing: usual)
        oneOffs.removeAll { $0.date == Self.key(for: date) }
        corrections.removeAll { $0.usual == usual }
    }

    /// Leaves out one of a date's times, on that date only.
    mutating func remove(_ change: Change, only date: Date, weather: DayWeather?) {
        guard var day = day(on: date, weather: weather) else { return }
        day.remove(change)
        keep(day.changes, on: date)
    }

    /// Leaves out one of a date's times for good.
    mutating func remove(_ change: Change, from date: Date, weather: DayWeather?) {
        guard let index = index(week: .of(date), weather: weather) else { return }
        days[index].remove(usual(for: change, on: date, day: index, weather: weather))
        oneOffs.removeAll { $0.date == Self.key(for: date) }
    }

    /// The usual change that one of a date's times stands in for.
    private func usual(for change: Change, on date: Date, day index: Int, weather: DayWeather?) -> Change {
        if days[index].changes.contains(change) { return change }
        let key = Self.key(for: date)
        return corrections.last { $0.date == key && $0.wanted == change }?.usual ?? change
    }

    private mutating func keep(_ changes: [Change], on date: Date) {
        let key = Self.key(for: date)
        // Dates in this form sort like dates.
        oneOffs.removeAll { $0.date == key || $0.date < Self.key(for: .now) }
        oneOffs.append(OneOff(date: key, changes: changes))
    }

    /// Makes a change the usual one once it was wanted on enough dates.
    private mutating func adopt(_ change: Change, for usual: Change, day index: Int) {
        let same = corrections.filter {
            $0.usual == usual && $0.wanted.target == change.target && abs($0.wanted.minute - change.minute) <= Self.closeEnough
        }
        guard same.count >= Self.habit else { return }
        days[index].set(change, replacing: usual)
        corrections.removeAll { $0.usual == usual }
    }
}
