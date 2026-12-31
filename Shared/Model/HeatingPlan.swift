/// How warm a heater should be through the day. Home Assistant follows it, so it works with every phone off, and the
/// app reads it back from there.
struct HeatingPlan: Codable, Equatable, Sendable {
    enum Week: String, Codable, CaseIterable, Sendable {
        case all, weekdays, weekends
    }

    /// From this minute of the day until the next change.
    struct Change: Codable, Hashable, Sendable {
        /// Minutes since midnight.
        var minute: Int
        var target: HeatingTarget
    }

    /// Part of a day that stays the same.
    struct Stretch: Equatable, Sendable {
        let minutes: Range<Int>
        let target: HeatingTarget
    }

    /// The changes on one kind of day, earliest first. The last one holds until the first one of the next day.
    struct Day: Codable, Equatable, Sendable {
        var week = Week.all
        /// Nil when the weather makes no difference.
        var weather: DayWeather?
        var changes: [Change]
    }

    /// What to do while everyone is out. It never asks for more heating or cooling than the time of day does.
    struct Away: Codable, Equatable, Sendable {
        var isOn: Bool
        var target: HeatingTarget
        /// After a full day.
        var longTarget: HeatingTarget
        /// Whether a room sensor that sees someone counts too, for guests and for phones that are wrong.
        var countsSensors = false
        /// Whether to start again when a phone heads home, instead of when it arrives.
        var startsOnTheWay = false
    }

    /// One date with other times than usual.
    struct OneOff: Codable, Equatable, Sendable {
        /// Such as "2026-12-30".
        let date: String
        var changes: [Change]
    }

    /// A change that was made for one date only. The same one often enough becomes the usual.
    struct Correction: Codable, Equatable, Sendable {
        let date: String
        let usual: Change
        let wanted: Change
    }

    var days: [Day]
    var away: Away
    /// How long the house takes to warm up. With it, warmer times are when it should be warm, and the heat starts before.
    var warmUp: WarmUp?
    var oneOffs: [OneOff] = []
    var corrections: [Correction] = []

    var dependsOnWeather: Bool { days.contains { $0.weather != nil } }
    var hasWeekends: Bool { days.contains { $0.week == .weekends } }

    /// Where the kind of day that fits is in `days`. Unknown weather counts as cold, which is the safe guess.
    func index(week: Week, weather: DayWeather?) -> Int? {
        days.firstIndex { day in
            (day.week == .all || day.week == week) && (day.weather == nil || day.weather == weather ?? .cold)
        }
    }

    /// Keeps one list for the whole week, or makes a second one for weekends that starts out the same.
    mutating func setHasWeekends(_ hasWeekends: Bool) {
        guard hasWeekends != self.hasWeekends else { return }
        days = days.filter { $0.week != .weekends }.flatMap { day in
            var first = day
            first.week = hasWeekends ? .weekdays : .all
            var second = day
            second.week = .weekends
            return hasWeekends ? [first, second] : [first]
        }
    }
}

extension HeatingPlan {
    /// Plans saved by older versions of the app have only days and away.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        days = try values.decode([Day].self, forKey: .days)
        away = try values.decode(Away.self, forKey: .away)
        warmUp = try values.decodeIfPresent(WarmUp.self, forKey: .warmUp)
        oneOffs = try values.decodeIfPresent([OneOff].self, forKey: .oneOffs) ?? []
        corrections = try values.decodeIfPresent([Correction].self, forKey: .corrections) ?? []
    }
}

extension HeatingPlan.Away {
    /// A plan saved by an older version of the app doesn't have the two switches, and then they are off.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        isOn = try values.decode(Bool.self, forKey: .isOn)
        target = try values.decode(HeatingTarget.self, forKey: .target)
        longTarget = try values.decode(HeatingTarget.self, forKey: .longTarget)
        countsSensors = try values.decodeIfPresent(Bool.self, forKey: .countsSensors) ?? false
        startsOnTheWay = try values.decodeIfPresent(Bool.self, forKey: .startsOnTheWay) ?? false
    }
}

extension HeatingPlan.Day {
    /// The change that holds at a minute of the day. Before the first one, last night's still does.
    func change(at minute: Int) -> HeatingPlan.Change? {
        changes.last { $0.minute <= minute } ?? changes.last
    }

    /// The whole day, midnight to midnight, in stretches that stay the same.
    var stretches: [HeatingPlan.Stretch] {
        let starts = [0] + changes.map(\.minute).filter { $0 > 0 }
        return zip(starts, starts.dropFirst() + [24 * 60]).compactMap { start, end in
            change(at: start).map { HeatingPlan.Stretch(minutes: start..<end, target: $0.target) }
        }
    }

    /// Whether it asks for more heat than the time before it.
    func isWarmer(_ change: HeatingPlan.Change) -> Bool {
        let before = changes.last { $0.minute < change.minute } ?? changes.last
        return (change.target.warmTo ?? 0) > (before?.target.warmTo ?? 0)
    }

    /// Adds a change, or replaces the one at the same minute.
    mutating func set(_ change: HeatingPlan.Change, replacing old: HeatingPlan.Change? = nil) {
        changes.removeAll { $0 == old || $0.minute == change.minute }
        changes.append(change)
        changes.sort { $0.minute < $1.minute }
    }

    /// Removes a change, unless it is the only one: a day always needs a temperature.
    mutating func remove(_ change: HeatingPlan.Change) {
        guard changes.count > 1 else { return }
        changes.removeAll { $0 == change }
    }
}
