import Foundation

extension Alarm {
    /// The house's own, see README.md. Some cameras bring one too.
    static let panelID = "alarm_control_panel.alarm"
    /// What keeps the room and the last person seen, both kept by Home Assistant's automations.
    static let roomID = "input_text.alarm_room"
    static let seenRoomID = "input_text.last_seen_room", seenTimeID = "input_datetime.last_seen_inside"
    /// Whether lights go on and off while the alarm is on.
    static let lightsID = "input_boolean.alarm_lights"
    static let helperIDs = [roomID, seenRoomID, seenTimeID, lightsID]

    init(id: String, in states: [String: EntityState]) {
        func text(_ id: String) -> String? {
            states[id].flatMap { $0.isReachable && !$0.state.isEmpty ? $0.state : nil }
        }
        self.init(id: id, state: State(states[id]), room: text(Self.roomID))
        if let isOn = text(Self.lightsID) { lights = Lights(id: Self.lightsID, isOn: isOn == "on") }
        if let room = text(Self.seenRoomID), let time = states[Self.seenTimeID]?.attributes["timestamp"]?.number {
            lastSeen = Sight(room: room, time: Date(timeIntervalSince1970: time))
        }
    }
}

extension Alarm.State {
    init(_ entity: EntityState?) {
        self = switch entity?.state {
        case "disarmed": .off
        case "arming": .leaving
        case "armed_away": .on
        case "pending": .noticed
        case "triggered": .sounding
        default: .unreachable
        }
    }
}
