import SwiftUI

/// What a shelf holds, with what it can do beside it.
struct ShelfHeader<Trailing: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack {
            Text(title).font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
            Spacer()
            trailing
        }
        .frame(minHeight: 44)
    }
}
