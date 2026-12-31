import SwiftUI

/// Something in a list to turn on and off. Its name opens a page when there is more to it.
struct SwitchRow: View {
    let name: String
    let status: String
    let symbol: String
    let isOn: Bool
    var isReachable = true
    var page: WatchPage?
    let onSwitch: () -> Void

    var body: some View {
        HStack {
            if let page {
                NavigationLink(value: page) { label }.buttonStyle(.plain)
            } else {
                label
            }
            Button(action: onSwitch) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(isOn ? .black : .white)
                    .frame(width: 38, height: 38)
                    .background(isOn ? Color.glow : .raisedCard, in: .circle)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(name)
            .accessibilityValue(isOn ? "On" : "Off")
        }
        .disabled(!isReachable)
        .opacity(isReachable ? 1 : 0.5)
        .sensoryFeedback(.selection, trigger: isOn)
    }

    private var label: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.body.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.8)
            Text(status).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(.rect)
    }
}
