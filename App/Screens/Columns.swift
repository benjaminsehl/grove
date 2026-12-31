import SwiftUI

/// Two groups side by side where there is room, as on an iPad, and one above the other where there isn't.
struct Columns<Leading: View, Trailing: View>: View {
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing
    @State private var isWide = false

    var body: some View {
        let layout = isWide
            ? AnyLayout(HStackLayout(alignment: .top, spacing: 24))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 12) { leading }.frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 12) { trailing }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .noticesColumns($isWide)
    }
}

extension View {
    /// Says whether this view is wide enough for two columns.
    func noticesColumns(_ isWide: Binding<Bool>) -> some View {
        onGeometryChange(for: Bool.self) { $0.size.width >= 700 } action: { isWide.wrappedValue = $0 }
    }
}
