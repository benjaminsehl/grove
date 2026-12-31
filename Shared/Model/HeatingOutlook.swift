import Foundation

/// How warm the house will be if its plan is followed, and when the heat will run for that.
struct HeatingOutlook: Equatable, Sendable {
    struct Point: Equatable, Sendable {
        let time: Date
        let degrees: Double
        let isHeating: Bool
    }

    static let length: TimeInterval = 18 * 3600
    /// The thermostat was seen to start this far below its target, and to stop this far above it.
    private static let startsBelow = 0.5, stopsAbove = 0.6

    private(set) var points: [Point]
    /// When the heat comes on ahead of a warmer time. Nil when it won't, or already has.
    private(set) var start: Date?

    init(
        _ plan: HeatingPlan, in house: HouseHeat, warmTo: Double, isHeating: Bool, isWarmingUp: Bool = false,
        outside: OutsideHours, weather: DayWeather?, from now: Date
    ) {
        points = [Point(time: now, degrees: house.air, isHeating: isHeating)]
        var house = house
        var isHeating = isHeating
        var isWarmingUp = isWarmingUp
        var target: Double? = warmTo
        var isEased = plan.warmUp != nil && plan.day(on: now, weather: weather).map { day in
            day.followed(at: now.minuteOfDay, by: warmTo).map(day.isEased) ?? false
        } ?? false
        /// What the thermostat is told, to get to the target.
        var told: Double? { target.map { $0 - (isEased ? isWarmingUp ? Easing.whenCold : Easing.usual : 0) } }
        var before = now
        // On the same five minutes as the plan itself.
        let first = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / HouseHeat.step).rounded(.up) * HouseHeat.step)
        for time in stride(from: first, through: now + Self.length, by: HouseHeat.step) {
            let kind = Calendar.current.isDate(time, inSameDayAs: now) ? weather : outside.weather(on: time) ?? weather
            guard let day = plan.day(on: time, weather: kind), let hour = outside.hour(at: time) else { break }
            let asked = Self.asked(by: day, at: time, after: before)
            let early = asked == nil ? plan.warmUp?.change(ahead: time.minuteOfDay, in: day, from: house.air, askedFor: target) : nil
            if early != nil, start == nil { start = time }
            if let new = asked ?? early {
                let old = told
                target = new.target.warmTo
                isEased = plan.warmUp != nil && day.isEased(new)
                isWarmingUp = isWarmingUp || house.air <= (target ?? 0) - Easing.cold
                if let told, told > old ?? 0, told > house.air { isHeating = true }
            }
            if let told {
                if house.air <= told - Self.startsBelow { isHeating = true }
                if house.air >= told + Self.stopsAbove { isHeating = false }
                isWarmingUp = isWarmingUp && isHeating
            } else {
                isHeating = false
            }
            house.advance(isHeating: isHeating, outside: hour.degrees, sun: outside.sun(at: time))
            points.append(Point(time: time, degrees: house.air, isHeating: isHeating))
            before = time
        }
    }

    /// The change that was reached since the last step. Only a time of its own changes anything, not midnight.
    private static func asked(by day: HeatingPlan.Day, at time: Date, after before: Date) -> HeatingPlan.Change? {
        let last = Calendar.current.isDate(before, inSameDayAs: time) ? before.minuteOfDay : -1
        return day.changes.last { $0.minute > last && $0.minute <= time.minuteOfDay }
    }

    func point(nearest time: Date) -> Point? {
        points.min { abs($0.time.timeIntervalSince(time)) < abs($1.time.timeIntervalSince(time)) }
    }
}
