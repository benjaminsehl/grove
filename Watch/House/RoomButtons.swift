import SwiftUI

/// What to do with the outlined room, along the bottom: switch its lights, if it has any, or go in.
struct RoomButtons: View {
    let room: Room
    let onSwitch: () -> Void
    let onEnter: () -> Void

    private static let height: CGFloat = 42

    var body: some View {
        HStack(spacing: 8) {
            if !room.lights.isEmpty { bulb }
            Button(action: onEnter) {
                Label("Enter", systemImage: "arrow.right")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, minHeight: Self.height)
                    .background(Color.raisedCard, in: .capsule)
            }
            .accessibilityLabel("Enter \(room.name)")
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
    }

    private var bulb: some View {
        Button(action: onSwitch) {
            Image(systemName: "lightbulb.fill")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(room.isLit ? .black : .white)
                .frame(width: 56, height: Self.height)
                .background(room.isLit ? Color.glow : .raisedCard, in: .capsule)
        }
        .disabled(room.reachableLights.isEmpty)
        .accessibilityLabel("\(room.name) lights")
        .accessibilityValue(room.status)
    }
}
