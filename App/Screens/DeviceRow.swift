import SwiftUI

/// A device's name and what it is doing, with its control beside them.
struct DeviceRow<Control: View>: View {
    let name: String
    let status: String
    @ViewBuilder let control: Control

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.body.weight(.semibold))
                Text(status).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            control
        }
        .frame(minHeight: 72)
    }
}
