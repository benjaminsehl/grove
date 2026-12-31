import SwiftUI

/// The hours below a strip of a day.
struct NapHours: View {
    let day: NapDay

    var body: some View {
        HStack {
            Text(day.time.start, format: .dateTime.hour())
            Spacer()
            Text(day.time.end, format: .dateTime.hour())
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }
}
