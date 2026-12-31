import SwiftUI

/// A round button for a lower corner. It lights up while what it switches is on.
struct CornerButton: View {
    let name: String
    let symbol: String
    var isOn = false
    let action: () -> Void

    var body: some View {
        Button(action: action) { CornerSymbol(symbol: symbol, isOn: isOn) }
            .buttonStyle(.plain)
            .accessibilityLabel(name)
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
