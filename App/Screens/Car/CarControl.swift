import SwiftUI

/// A round button beside the car. It pulses until the car answers, and leaves its place empty when the car doesn't have it.
struct CarControl: View {
    static let size: CGFloat = 54

    let car: Car
    let control: Car.Control
    let name: String
    let symbol: String
    let isOn: Bool
    var tint = Color.glow
    let action: () -> Void
    @Environment(HouseStore.self) private var store
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let isPending = store.isPending(control, on: car)
        Group {
            if car.has(control) {
                Button(action: action) {
                    Image(systemName: symbol)
                        .font(.title3)
                        .symbolEffect(.pulse, isActive: isPending)
                        .foregroundStyle(isOn ? .black : .primary)
                        .frame(width: Self.size, height: Self.size)
                        .background(isOn ? tint : Color.primary.opacity(0.08), in: .circle)
                        .overlay { Circle().strokeBorder(.primary.opacity(0.12)) }
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .disabled(isPending)
                .opacity(isEnabled ? 1 : 0.35)
                .animation(.smooth, value: isOn)
                .sensoryFeedback(.selection, trigger: isOn)
                .accessibilityLabel(name)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            } else {
                Color.clear
            }
        }
        .frame(maxHeight: .infinity)
    }
}
