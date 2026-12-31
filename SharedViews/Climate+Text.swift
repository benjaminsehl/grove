import Foundation

extension Climate {
    var status: String {
        guard let setting else { return "Offline" }
        if setting.mode == .off { return "Off" }
        return activity?.rawValue.capitalized ?? "Idle"
    }

    /// What it is doing and how warm it is, such as "Heating, 18.4° now".
    var detail: String {
        guard let current, setting != nil else { return status }
        return "\(status), \(current.degrees) now"
    }

    /// Says how old its news is, when that is too old to pass for how it is now.
    func staleness(at now: Date) -> String? {
        guard isStale(at: now), let reported else { return nil }
        return "Last heard from \(reported.moment(at: now))"
    }

    /// Says that the heater doesn't take the temperature its plan asks for. Home Assistant keeps asking for hours.
    func refusal(at now: Date, weather: DayWeather?) -> String? {
        guard let setting, let schedule, schedule.isRunning, let since = schedule.askingSince,
              now.timeIntervalSince(since) > 120,
              // A plan also stays busy while someone is on the way home, with the heater already set.
              let day = schedule.plan?.day(on: now, weather: weather), let usual = day.change(at: now.minuteOfDay)?.target,
              let early = day.followed(at: now.minuteOfDay, by: setting.warmTo ?? 0)?.target,
              !setting.satisfies(usual.setting), !setting.satisfies(early.setting)
        else { return nil }
        return "Not taking the schedule’s temperature"
    }
}

extension Double {
    /// A temperature such as 18.5°.
    var degrees: String { formatted(.number.precision(.fractionLength(0...1))) + "°" }
}
