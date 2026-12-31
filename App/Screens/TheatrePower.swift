import SwiftUI

/// Starts or stops the whole theatre with one tap. While the receiver only plays music, it offers both.
struct TheatrePower: View {
    let theatre: Theatre
    @Environment(HouseStore.self) private var store

    var body: some View {
        HStack(spacing: 8) {
            if !theatre.isOn || theatre.isWithoutPicture {
                button("Start", color: .backdrop, fill: .primary) { store.start(theatre) }
                    .accessibilityLabel(theatre.isOn ? "Start the projector and Apple TV" : "Start the theatre")
            }
            if theatre.isOn {
                button("Turn off", color: .primary, fill: .wall) { store.stop(theatre) }
                    .accessibilityLabel("Turn off the theatre")
            }
        }
        .disabled(store.status != .live || theatre.reachableNames.isEmpty || isSwitching)
        .sensoryFeedback(.impact, trigger: theatre.isOn)
    }

    private func button(
        _ title: LocalizedStringKey, color: some ShapeStyle, fill: some ShapeStyle, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.callout.weight(.semibold))
                .foregroundStyle(color)
                .padding(.horizontal, 18)
                .frame(minHeight: 44)
                .background(fill, in: .capsule)
        }
        .buttonStyle(.plain)
    }

    private var isSwitching: Bool { theatre.deviceIDs.contains { store.isSwitching($0) } }
}
