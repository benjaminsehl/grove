import SwiftUI
import WidgetKit

/// The door, the rooms lit and the temperature, on the Lock Screen. Tap it to open the app.
struct LockScreenWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "lock-screen", intent: ChooseFact.self, provider: LockScreenProvider()) { entry in
            LockScreenView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("House at a Glance")
        .description("The door, rooms lit and temperature. Tap the round one while editing to choose what it shows.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}
