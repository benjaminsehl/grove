import SwiftUI

/// Cooler and warmer, one step at a time. It waits for the tapping to stop, then passes on one change.
struct TemperatureStepper: View {
    let name: String
    let value: Double
    let range: ClosedRange<Double>
    let step: Double
    /// Fills the width of a page, instead of sitting at the end of a row.
    var isLarge = false
    /// Passes on every tap at once, for a page that is saved later.
    var isInstant = false
    let onChange: (Double) -> Void
    @State private var draft: Double?

    var body: some View {
        HStack(spacing: 4) {
            button("Cooler", "minus", by: -step)
            Text((draft ?? value).degrees)
                .font(isLarge ? .system(size: 72, weight: .bold) : .body.weight(.semibold))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .frame(maxWidth: isLarge ? .infinity : 60)
            button("Warmer", "plus", by: step)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
        .task(id: draft) {
            guard draft != nil else { return }
            try? await Task.sleep(for: .milliseconds(700))
            if !Task.isCancelled { commit() }
        }
        .onDisappear(perform: commit)
    }

    private func button(_ title: String, _ symbol: String, by change: Double) -> some View {
        let next = (draft ?? value) + change
        let size: CGFloat = isLarge ? 60 : 44
        // The size and shape belong to the label, because a plain button only takes taps on that.
        return Button {
            if isInstant { onChange(next) } else { draft = next }
        } label: {
            Label("\(name), \(title.lowercased())", systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(isLarge ? .title2 : .body)
                .frame(width: size, height: size)
                .background(.button, in: .circle)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!range.contains(next))
        .sensoryFeedback(.selection, trigger: draft ?? value)
    }

    private func commit() {
        guard let draft else { return }
        self.draft = nil
        if draft != value { onChange(draft) }
    }
}
