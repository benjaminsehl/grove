import Foundation

extension Climate {
    /// How far its plan has it set under what is wanted now, before that is added back by `asWanted`.
    func easing(at now: Date, in house: House) -> Double {
        guard let schedule, schedule.isRunning, let plan = schedule.plan, plan.warmUp != nil, !house.isAway(for: plan),
              let warmTo = setting?.warmTo, let day = plan.day(on: now, weather: house.outdoors?.day),
              let change = day.followed(at: now.minuteOfDay, by: warmTo), day.isEased(change), let wanted = change.target.warmTo
        else { return 0 }
        // The plan stays busy for as long as the house warms up.
        let isWarmingUp = schedule.askingSince != nil && abs(warmTo - (wanted - Easing.whenCold)) < 0.1
        return isWarmingUp ? Easing.whenCold : Easing.usual
    }

    /// What to tell it when someone wants other temperatures: the opposite of `asWanted`.
    func told(for wanted: ClimateSetting, at now: Date, in house: House) -> ClimateSetting {
        var setting = wanted
        setting.warmTo = wanted.warmTo.map { $0 - min(easing(at: now, in: house), Easing.usual) }
        return setting
    }

    /// The temperature that is wanted in the house, instead of what the heater was told to get there.
    func asWanted(at now: Date, in house: House) -> Climate {
        let easing = easing(at: now, in: house)
        guard easing > 0, let warmTo = setting?.warmTo else { return self }
        var climate = self
        climate.setting?.warmTo = warmTo + easing
        return climate
    }
}
