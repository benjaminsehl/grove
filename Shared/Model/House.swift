import Foundation

/// Everything the app shows about one home, at one moment.
struct House: Codable, Equatable, Sendable {
    var floors: [Floor]
    var scenes: [HouseScene]
    var climate: [Climate] = []
    var players: [MediaPlayer] = []
    var doors: [Door] = []
    /// Nil in a house without one.
    var alarm: Alarm?
    var cameras: [Camera] = []
    var projector: Projector?
    /// Nil in a house that leaves starting a film to the app.
    var movieScript: MovieScript?
    var appliances: [Appliance] = []
    var car: Car?
    var outdoors: Outdoors?
    /// The next one. It comes a minute or so earlier or later each day, so its time of day holds for today too.
    var sunset: Date?
    /// The next one, whose time of day holds for today too.
    var sunrise: Date?
    /// Whether everyone whose phone is followed is out. Nil when nobody is followed.
    var isEveryoneOut: Bool?
    /// Whether everyone whose phone is followed is out, even if a child or a sitter is home.
    var areParentsOut = false
    /// Whether a room sensor sees someone now. Nil when there are no such sensors.
    var isSomeoneSeen: Bool?

    var rooms: [Room] { floors.flatMap(\.rooms) }
    var lights: [Light] { rooms.flatMap(\.lights) }
    var fans: [Fan] { rooms.flatMap(\.fans) }
    /// Everything with a temperature to set, with the heaters inside fans.
    var heaters: [Climate] { climate + fans.compactMap(\.heater) }

    func room(_ id: Room.ID) -> Room? {
        rooms.first { $0.id == id }
    }

    /// A copy of the house with some devices in a different state.
    func setting(_ states: [String: DeviceState]) -> House {
        var house = self
        for floor in house.floors.indices {
            for room in house.floors[floor].rooms.indices {
                for light in house.floors[floor].rooms[room].lights.indices {
                    let id = house.floors[floor].rooms[room].lights[light].id
                    if let state = states[id] { house.floors[floor].rooms[room].lights[light].apply(state) }
                }
                house.floors[floor].rooms[room].fans = house.floors[floor].rooms[room].fans.map { fan in
                    var fan = fan
                    if case .fan(let change) = states[fan.id] { fan = fan.applying(change) }
                    fan.heater = fan.heater?.setting(states)
                    return fan
                }
            }
        }
        house.climate = house.climate.map { $0.setting(states) }
        for index in house.players.indices {
            if case .media(let change) = states[house.players[index].id] {
                house.players[index] = house.players[index].applying(change)
            }
        }
        for index in house.doors.indices {
            if case .door(let state) = states[house.doors[index].id], state != house.doors[index].state {
                house.doors[index].state = state
                house.doors[index].since = nil
            }
        }
        if let id = house.alarm?.id, case .alarm(let state) = states[id] { house.alarm?.state = state }
        if let id = house.alarm?.lights?.id, case .alarmLights(let isOn) = states[id] { house.alarm?.lights?.isOn = isOn }
        house.car = house.car?.setting(states)
        if let id = house.projector?.id, case .projector(let state) = states[id] {
            house.projector?.state = state
        }
        return house
    }

    /// Whether a device has reached the state it was asked for.
    func confirms(_ target: DeviceState, for id: String) -> Bool {
        switch target {
        case .light(let state): lights.first { $0.id == id }?.state.satisfies(state) ?? false
        case .lit: lights.first { $0.id == id }?.state.isOn ?? false
        case .color(let color): lights.contains { $0.id == id && $0.state.isOn && $0.color == color }
        case .climate(let setting): heaters.first { $0.id == id }?.setting?.satisfies(setting) ?? false
        case .media(let change): players.first { $0.id == id }?.satisfies(change) ?? false
        case .schedule(let isRunning): climate.contains { $0.schedule?.id == id && $0.schedule?.isRunning == isRunning }
        case .door(let state): doors.first { $0.id == id }?.state == state
        case .alarm(let state): alarm?.id == id && alarm?.state == state
        case .alarmLights(let isOn): alarm?.lights == Alarm.Lights(id: id, isOn: isOn)
        case .projector(let state): projector?.id == id && projector?.state == state
        case .fan(let change): fans.first { $0.id == id }?.satisfies(change) ?? false
        case .car(let change): car?.satisfies(change) ?? false
        }
    }

    func name(of id: String) -> String? {
        // In two parts, because the compiler gives up on one long one.
        let device = lights.first { $0.id == id }?.name ?? heaters.first { $0.id == id }?.name
            ?? players.first { $0.id == id }?.name
            ?? doors.first { $0.id == id }?.name
            ?? cameras.first { $0.id == id }?.name
        return device
            ?? (projector?.id == id ? "Projector" : nil)
            ?? alarm?.name(of: id)
            ?? fans.first { $0.id == id }?.name
            ?? climate.first { $0.schedule?.id == id }.map { "\($0.name) schedule" }
            ?? car.flatMap { id.hasPrefix($0.id + "/") ? $0.name : nil }
    }
}
