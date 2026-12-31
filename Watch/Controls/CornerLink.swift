import SwiftUI

/// A round button for a lower corner that opens a page.
struct CornerLink: View {
    let name: String
    let symbol: String
    let page: WatchPage

    var body: some View {
        NavigationLink(value: page) { CornerSymbol(symbol: symbol) }
            .buttonStyle(.plain)
            .accessibilityLabel(name)
    }
}
