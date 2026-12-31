import SwiftUI

/// Names the lamp under the finger, and says how bright it is.
struct LampLabel: View {
    let lamp: Room?

    var body: some View {
        ZStack {
            if let lamp {
                HStack(spacing: 8) {
                    Text(lamp.name).fontWeight(.semibold)
                    Text(lamp.status).monospacedDigit().foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .glassEffect()
                .padding()
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: lamp == nil)
        .allowsHitTesting(false)
    }
}

#Preview {
    LampLabel(lamp: House.demo.room("kitchen"))
}
