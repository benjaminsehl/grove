import Foundation

extension House {
    /// A copy with the parts of the heating and the weather that Home Assistant keeps outside its states.
    func adding(_ plans: [String: HeatingPlan], _ today: DayWeather?, isWhite: Bool?) -> House {
        var house = self
        house.climate = climate.map { climate in
            var climate = climate
            let plan = climate.schedule.flatMap { plans[$0.id] }
            climate.schedule?.plan = plan
            return climate
        }
        house.outdoors?.day = today
        house.outdoors?.isWhite = isWhite
        return house
    }

    /// Shows the temperatures that are wanted, where a plan tells a heater something else to get there.
    func asWanted(at now: Date = .now) -> House {
        var house = self
        house.climate = climate.map { $0.asWanted(at: now, in: self) }
        return house
    }
}
