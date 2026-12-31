extension HouseStore {
    func toggle(_ room: Room) {
        if let command = house?.switching(room, on: !room.isLit) { send(command) }
    }

    func toggle(_ light: Light) {
        if light.state.isOn {
            send(.turnOff([light.id]))
        } else if let command = house?.turningOn([light]) {
            send(command)
        }
    }

    func set(_ color: LightColor, on light: Light) {
        send(.setColor(light.id, color))
    }

    /// Dims the lights that are on, or brings up every dimmer when the room is dark. All the way down is off.
    func dim(_ room: Room, to brightness: Double) {
        if brightness < 0.01 {
            send(.turnOff(room.lights.filter(\.state.isOn).map(\.id)))
        } else {
            let lit = room.dimmers.filter(\.state.isOn)
            send(.dim((lit.isEmpty ? room.dimmers : lit).map(\.id), to: brightness))
        }
    }

    func turnOn(_ floor: Floor) {
        if let command = house?.turningOn(floor.reachableLights) { send(command) }
    }

    func turnOff(_ floor: Floor) {
        send(.turnOff(floor.reachableLights.map(\.id)))
    }
}
