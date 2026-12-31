import SwiftUI

/// The wide button at the end of a device's page that turns it on or off.
struct PowerButton: View {
    let isOn: Bool
    let onChange: (Bool) -> Void

    var body: some View {
        Button { onChange(!isOn) } label: {
            Text(isOn ? "Turn off" : "Turn on")
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 56)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .background(.card, in: .capsule)
        .sensoryFeedback(.selection, trigger: isOn)
    }
}
