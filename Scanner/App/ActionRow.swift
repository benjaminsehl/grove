import SwiftUI

/// The inside of a wide button that says what it does.
struct ActionRow: View {
    let title: String
    let symbol: String
    let detail: String
    var isDone = false

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.title3).foregroundStyle(.ember).frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: isDone ? "checkmark" : "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(isDone ? .ember : .secondary)
                .accessibilityHidden(true)
        }
        .padding(16)
        .frame(minHeight: 64)
        .cardBackground()
        .contentShape(.rect(cornerRadius: 20))
    }
}
