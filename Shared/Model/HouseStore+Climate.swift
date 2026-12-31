extension HouseStore {
    func setMode(_ mode: ClimateSetting.Mode, of climate: Climate) {
        send(.setMode(climate.id, ClimateSetting(mode: mode)))
    }

    /// Changes one temperature. The other is read now, so two quick changes don't undo each other.
    func setTemperature(of id: Climate.ID, warmTo: Double? = nil, coolTo: Double? = nil) {
        guard let setting = house?.heaters.first(where: { $0.id == id })?.setting else { return }
        let change = ClimateSetting(mode: setting.mode, warmTo: warmTo, coolTo: coolTo)
        send(.setTemperature(id, setting.changed(to: change)))
    }

    func setSchedule(_ schedule: HeatingSchedule, isRunning: Bool) {
        send(.setSchedule(schedule.id, isRunning: isRunning))
    }
}
