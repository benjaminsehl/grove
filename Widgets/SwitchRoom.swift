import AppIntents

/// Turns a room's lights on or off. The system fills in `value` when a control is tapped.
struct SwitchRoom: SetValueIntent {
    static let title: LocalizedStringResource = "Switch a Room’s Lights"
    static let isDiscoverable = false

    @Parameter(title: "Room") var room: String
    @Parameter(title: "On") var value: Bool

    init() {}

    init(room: Room.ID, isOn: Bool) {
        self.room = room
        value = isOn
    }

    func perform() async throws -> some IntentResult {
        let (room, isOn) = (room, value)
        try await WidgetHouse().perform { house in house.room(room).flatMap { house.switching($0, on: isOn) } }
        return .result()
    }
}
