import SwiftUI
import WidgetKit

/// Without recent news it is only a way into the app.
struct GlanceView: View {
    let glance: HouseGlance?
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline: Label(title, systemImage: symbol)
        case .accessoryCorner: icon.font(.title2).widgetLabel(title)
        case .accessoryRectangular: details
        default: GlanceCircle(symbol: symbol, text: glance?.litRooms.formatted(), label: title)
        }
    }

    private var title: String { glance?.lights ?? "Grove" }
    private var symbol: String { glance == nil ? "house.fill" : "lightbulb.fill" }

    private var icon: some View {
        Image(systemName: symbol).foregroundStyle(.glow).widgetAccentable()
    }

    private var details: some View {
        HStack {
            icon.font(.title2)
            VStack(alignment: .leading) {
                Text(title).font(.headline)
                Text(glance?.inside.map { "\($0.degrees) inside" } ?? "Open scenes").foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }
}
