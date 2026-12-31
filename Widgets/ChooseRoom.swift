import AppIntents

struct ChooseRoom: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Choose a Room"

    @Parameter(title: "Room") var room: RoomEntity?
}
