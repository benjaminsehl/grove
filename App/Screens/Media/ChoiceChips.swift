import SwiftUI

/// Names side by side, one of them chosen and always in view.
struct ChoiceChips<Choice: Hashable>: View {
    let choices: [Choice]
    let chosen: Choice?
    let onChoose: (Choice) -> Void
    let name: (Choice) -> String
    var symbol: (Choice) -> String? = { _ in nil }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView(.horizontal) {
                HStack(spacing: 8) { ForEach(choices, id: \.self, content: chip) }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .onChange(of: chosen, initial: true) { showChosen(scroll) }
            // One that comes or goes moves the others.
            .onChange(of: choices) { showChosen(scroll) }
        }
    }

    private func showChosen(_ scroll: ScrollViewProxy) {
        guard let chosen else { return }
        withAnimation { scroll.scrollTo(chosen) }
    }

    private func chip(_ choice: Choice) -> some View {
        let isChosen = choice == chosen
        return Button { onChoose(choice) } label: {
            HStack(spacing: 7) {
                if let symbol = symbol(choice) { Image(systemName: symbol).font(.footnote.weight(.semibold)) }
                Text(name(choice))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isChosen ? AnyShapeStyle(.backdrop) : AnyShapeStyle(.primary))
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(.primary.opacity(isChosen ? 1 : 0.1), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
