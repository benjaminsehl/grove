import SwiftUI
import WidgetKit

/// One floor of the house on the Home Screen, with lit rooms glowing. Tap a room to switch its lights.
struct HouseWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "house", intent: ChooseFloor.self, provider: HouseProvider()) { entry in
            HouseWidgetView(entry: entry)
                .containerBackground(.backdrop, for: .widget)
                .environment(\.colorScheme, .dark)
        }
        .configurationDisplayName("Your House")
        .description("One floor from above. Tap a room to switch its lights.")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}
