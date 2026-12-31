import SwiftUI

/// A page behind a row of the settings. It opens with how things are now, in large words.
struct SettingsPage<Content: View>: View {
    let title: String
    let fact: String
    /// Whether everything is fine, which lights the page.
    let isFine: Bool
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(fact)
                    .font(.system(size: 48, weight: .semibold))
                    .tracking(-1.5)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
                    .padding(.horizontal, 18)
                    .padding(.top, 20)
                    .accessibilityAddTraits(.isHeader)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .buttonStyle(.plain)
            .padding()
            .animation(.smooth, value: fact)
        }
        .pageGlow(isFine ? .glow : .clear)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension View {
    /// Gives a list or form the same backdrop as every other page.
    func pageBackdrop() -> some View {
        scrollContentBackground(.hidden).background(.backdrop)
    }
}
