import Foundation

extension HouseCommand {
    /// The command for a house whose heaters are as they were told. A temperature is what someone wants in the house, and
    /// a plan that allows for warm radiators has its heater set lower than that.
    func call(in house: House?, at now: Date = .now) -> HomeAssistantSocket.Command {
        guard case .setTemperature(let id, let wanted) = self, let house,
              let climate = house.climate.first(where: { $0.id == id }), let schedule = climate.schedule
        else { return serviceCall }
        let setting = climate.told(for: wanted, at: now, in: house)
        guard climate.easing(at: now, in: house) == Easing.whenCold else { return HouseCommand.setTemperature(id, setting).serviceCall }
        // Its plan is still warming up the house, and could take this for its own doing. Switching it off and on ends only
        // that. Home Assistant does all of it, so a lost connection can't leave the plan off.
        func step(_ action: String, _ entity: String, _ data: [String: JSONValue] = [:]) -> JSONValue {
            .object(["action": .string(action), "target": .object(["entity_id": .string(entity)]), "data": .object(data)])
        }
        return ["type": "execute_script", "sequence": .array([
            step("automation.turn_off", schedule.id), step("automation.turn_on", schedule.id),
            step("climate.set_temperature", id, setting.homeAssistantTemperatures),
        ])]
    }
}
