import SwiftUI

/// The app's tabs as icons alone. A soft pill slides to the open one.
struct TabBar: View {
    let tabs: [AppTab]
    @Binding var chosen: AppTab
    /// Someone tapped the tab that is already open.
    let onReturn: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    static let height: CGFloat = 52
    private static let tabWidth: CGFloat = 72
    private static let margin: CGFloat = 4

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                Button { open(tab) } label: {
                    TabBarIcon(tab: tab, isChosen: tab == chosen)
                        .frame(width: Self.tabWidth, height: Self.height - Self.margin * 2)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.name)
                .accessibilityAddTraits(tab == chosen ? .isSelected : [])
                .accessibilityShowsLargeContentViewer { Label(tab.name, systemImage: tab.symbol) }
            }
        }
        .background(alignment: .leading) { pill }
        .padding(Self.margin)
        .glassEffect(.regular, in: .capsule)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
        .sensoryFeedback(.selection, trigger: chosen)
    }

    private func open(_ tab: AppTab) {
        if tab == chosen { onReturn() } else { chosen = tab }
    }

    private var pill: some View {
        Capsule()
            .fill(.primary.opacity(0.13))
            .frame(width: Self.tabWidth)
            .offset(x: CGFloat(tabs.firstIndex(of: chosen) ?? 0) * Self.tabWidth)
            .animation(reducesMotion ? nil : .spring(duration: 0.4, bounce: 0.25), value: chosen)
    }
}

extension View {
    /// Keeps a page's end above the tab bar. Every page needs it, because a navigation stack passes no safe area on.
    func clearOfTabBar() -> some View {
        safeAreaPadding(.bottom, TabBar.height)
    }
}

#Preview {
    @Previewable @State var chosen = AppTab.home
    TabBar(tabs: AppTab.allCases, chosen: $chosen) {}
}
