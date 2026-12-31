import SwiftUI
import WidgetKit

/// How many rooms are lit, on the Watch face. Tap it to open the scenes.
struct GlanceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "glance", provider: GlanceProvider()) { entry in
            GlanceView(glance: entry.glance)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Grove")
        .description("Rooms lit, and a quick way to your scenes.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryInline, .accessoryRectangular])
    }
}
