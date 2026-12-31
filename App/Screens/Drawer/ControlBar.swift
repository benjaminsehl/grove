import SwiftUI

/// One thing in the drawer: what it is and does, with its control at the end. The words open its page, if it has one.
struct ControlBar<Control: View>: View {
    let symbol: String
    let name: String
    var detail: String?
    var needsYou = false
    var page: HomePage?
    var height = DrawerSize.row
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 12) {
            if let page {
                NavigationLink(value: page) { words }.buttonStyle(.plain)
            } else {
                words
            }
            control
        }
        .padding(.horizontal, 16)
        .frame(minHeight: height)
        .cardBackground()
    }

    private var words: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(color)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.callout.weight(.semibold))
                if let detail { Text(detail).font(.footnote).foregroundStyle(color) }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        .frame(minHeight: height)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var color: AnyShapeStyle { needsYou ? AnyShapeStyle(.ember) : AnyShapeStyle(.secondary) }
}
