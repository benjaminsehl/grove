import Foundation

extension House {
    /// Turns lights on the way that suits their room and the time of day. Nil when none of them answers.
    func turningOn(_ lights: [Light], at date: Date = .now) -> HouseCommand? {
        let ids = Set(lights.map(\.id))
        let settings: [Light.ID: LightSetting] = rooms.reduce(into: [:]) { settings, room in
            let time = TimeOfDay(at: date, sunset: sunset, forChildren: room.isForChildren)
            settings.merge(room.settings(for: room.lights.filter { ids.contains($0.id) }, at: time)) { $1 }
        }
        return settings.isEmpty ? nil : .light(settings)
    }

    /// Turns off the lights that are on, or turns the room on for the time of day. Nil when there is nothing to do.
    func switching(_ room: Room, on isOn: Bool, at date: Date = .now) -> HouseCommand? {
        guard isOn != room.isLit else { return nil }
        return isOn ? turningOn(room.lights, at: date) : .turnOff(room.lights.filter(\.state.isOn).map(\.id))
    }
}
