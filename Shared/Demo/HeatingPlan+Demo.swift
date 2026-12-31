import Foundation

extension HeatingPlan {
    static let demoHouse = HeatingPlan(
        days: [
            day(.cold, [(5 * 60, 20, 26), (9 * 60, 21, 26), (20 * 60, 19, 26), (22 * 60, 18.5, 26)]),
            day(.mild, [(6 * 60, 19.5, 25), (22 * 60, 17.5, 24.5)]),
            day(.hot, [(5 * 60, 17, 24), (20 * 60, 18, 21)]),
        ],
        away: Away(
            isOn: true, target: HeatingTarget(warmTo: 17, coolTo: 28), longTarget: HeatingTarget(warmTo: 15, coolTo: 29)
        ),
        warmUp: WarmUp()
    )

    static let demoFloor = HeatingPlan(
        days: [day(nil, [(6 * 60, 28, nil), (9 * 60, nil, nil), (18 * 60, 28, nil), (22 * 60, nil, nil)])],
        away: Away(isOn: true, target: .off, longTarget: .off)
    )

    static let demoBaseboard = HeatingPlan(
        days: [day(nil, [(7 * 60, 19, nil), (23 * 60, 17, nil)])],
        away: Away(isOn: false, target: HeatingTarget(warmTo: 16), longTarget: HeatingTarget(warmTo: 14))
    )

    private static func day(_ weather: DayWeather?, _ changes: [(minute: Int, warmTo: Double?, coolTo: Double?)]) -> Day {
        Day(weather: weather, changes: changes.map {
            Change(minute: $0.minute, target: HeatingTarget(warmTo: $0.warmTo, coolTo: $0.coolTo))
        })
    }
}

extension Climate {
    /// Does what a running plan asks for at this time. The demo has nobody out.
    mutating func followPlan(at date: Date, weather: DayWeather?) {
        guard let schedule, schedule.isRunning,
              let target = schedule.plan?.day(on: date, weather: weather)?.change(at: date.minuteOfDay)?.target
        else { return }
        setting = setting?.changed(to: target.setting) ?? target.setting
        activity = nil
        if let current, let warmTo = target.warmTo, current < warmTo { activity = .heating }
        if let current, let coolTo = target.coolTo, current > coolTo { activity = .cooling }
    }
}
