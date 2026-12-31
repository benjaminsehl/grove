import AppIntents

struct ChooseFact: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose What to Show"
    static let description = IntentDescription("For the round widget. The others show everything.")

    @Parameter(title: "Show", default: .lights) var fact: GlanceFact
}
