import SwiftUI

/// The one thing a page is about, large enough to read at a glance.
struct BigValue: View {
    let text: String
    var name: String?
    var detail: String?

    var body: some View {
        VStack(spacing: 0) {
            if let name { Text(name).font(.footnote.weight(.semibold)).lineLimit(1) }
            Text(text)
                .font(.system(size: 50, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            if let detail { Text(detail).font(.footnote).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(.center) }
        }
        .padding(.horizontal, 8)
        .shadow(color: .black.opacity(0.5), radius: 6)
        .animation(.snappy, value: text)
        .accessibilityElement(children: .combine)
    }
}
