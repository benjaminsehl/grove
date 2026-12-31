import SwiftUI

/// A device and what it is doing, lit up when it needs someone.
struct DeviceStatus: View {
    let name: String
    let status: String
    let symbol: String
    let needsYou: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(needsYou ? AnyShapeStyle(.ember) : AnyShapeStyle(.secondary))
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.body.weight(.semibold))
                Text(status)
                    .font(.footnote)
                    .foregroundStyle(needsYou ? AnyShapeStyle(.ember) : AnyShapeStyle(.secondary))
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 60)
        .accessibilityElement(children: .combine)
    }
}
