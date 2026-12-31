import AppIntents

struct ChooseTiles: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose Buttons"
    static let description = IntentDescription("Rooms come first, then scenes. A small widget fits 4, a medium one 8.")

    @Parameter(title: "Rooms") var rooms: [RoomEntity]?
    @Parameter(title: "Scenes") var scenes: [SceneEntity]?
}
