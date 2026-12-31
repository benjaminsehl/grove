extension HouseStore {
    func turnOn(_ alarm: Alarm) {
        send(.arm(alarm.id))
    }

    func set(_ lights: Alarm.Lights, isOn: Bool) {
        send(.setAlarmLights(lights.id, isOn: isOn))
    }

    func turnOff(_ alarm: Alarm) {
        send(.disarm(alarm.id))
    }
}
