import SwiftUI
import WidgetKit

/// The round widget on a Watch face or Lock Screen: a symbol with a word or number under it.
struct GlanceCircle: View {
    let symbol: String
    let text: String?
    /// What VoiceOver says.
    let label: String

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: symbol).foregroundStyle(.ember).widgetAccentable()
                if let text { Text(text).font(.headline).lineLimit(1).minimumScaleFactor(0.5) }
            }
            .padding(.horizontal, 4)
        }
        .accessibilityElement()
        .accessibilityLabel(label)
    }
}
