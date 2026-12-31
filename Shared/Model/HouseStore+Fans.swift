extension HouseStore {
    func set(_ change: FanChange, on fan: Fan) {
        send(.setFan(fan.id, change))
    }

    /// Sets a speed the fan has. All the way down is off.
    func setSpeed(of fan: Fan, to speed: Double) {
        set(speed < 0.01 ? .power(false) : .speed(fan.nearestSpeed(to: speed)), on: fan)
    }
}
