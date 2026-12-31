import SwiftUI

/// What a row of the settings is about, and how that is now.
struct SettingsRow: View {
    var symbol: String?
    let name: String
    var value: String?
    /// Whether the value is something to look at.
    var needsYou = false
    var opensPage = true
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        HStack(spacing: 14) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 28)
                    .accessibilityHidden(true)
            }
            // Large text has no room for both on one line.
            let isLarge = textSize.isAccessibilitySize
            let layout = isLarge ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 14))
            layout {
                Text(name).fontWeight(.medium)
                if !isLarge { Spacer(minLength: 0) }
                if let value {
                    Text(value)
                        .fontWeight(needsYou ? .semibold : .regular)
                        .foregroundStyle(needsYou ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            if isLarge { Spacer(minLength: 0) }
            if opensPage {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 60)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
