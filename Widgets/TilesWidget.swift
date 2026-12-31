import SwiftUI
import WidgetKit

/// Four or eight buttons for the Home Screen: rooms to switch and scenes to run.
struct TilesWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "tiles", intent: ChooseTiles.self, provider: TilesProvider()) { entry in
            TilesView(entry: entry)
                .containerBackground(.backdrop, for: .widget)
                .environment(\.colorScheme, .dark)
        }
        .configurationDisplayName("Lights and Scenes")
        .description("Switches rooms and runs scenes with one tap.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}
