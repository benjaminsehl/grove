import SwiftUI

/// The colours a light takes, with a ring around the one it shows.
struct ColorSwatches: View {
    let light: Light
    @Environment(HouseStore.self) private var store

    var body: some View {
        let shown = light.state.isOn ? light.color : nil
        HStack(spacing: 8) {
            ForEach(light.colors) { color in
                Button { store.set(color, on: light) } label: {
                    Capsule()
                        .fill(color.swatch)
                        .padding(5)
                        .overlay { Capsule().strokeBorder(.primary, lineWidth: color == shown ? 3 : 0) }
                        .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(color.name)
                .accessibilityAddTraits(color == shown ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: shown)
    }
}
