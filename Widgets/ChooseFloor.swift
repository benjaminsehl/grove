import AppIntents

struct ChooseFloor: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose a Floor"
    static let description = IntentDescription("The main floor shows until you choose another.")

    @Parameter(title: "Floor") var floor: FloorEntity?
}
