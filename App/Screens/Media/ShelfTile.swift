import SwiftUI

/// Something to start with one tap, with a ring around it while it is on.
struct ShelfTile<Picture: View>: View {
    let name: String
    let isOn: Bool
    let size: CGSize
    let onTap: () -> Void
    @ViewBuilder let picture: Picture
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            onTap()
        } label: {
            picture
                .frame(width: size.width, height: size.height)
                .background(.card)
                .clipShape(.rect(cornerRadius: 12))
                .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.1)) }
                .overlay { if isOn { RoundedRectangle(cornerRadius: 16).stroke(.ember, lineWidth: 3).padding(-5) } }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .sensoryFeedback(.impact, trigger: taps)
    }
}

#Preview {
    ScrollView(.horizontal) {
        HStack {
            ForEach(ScreenApp.allCases) { app in
                ShelfTile(name: app.name, isOn: app == .netflix, size: CGSize(width: 132, height: 80)) {} picture: { AppPlate(app: app) }
            }
        }
        .padding()
    }
}
