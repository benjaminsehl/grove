import SwiftUI

/// A tab's icon, which fills in when its tab opens and makes a small move of its own.
struct TabBarIcon: View {
    let tab: AppTab
    let isChosen: Bool
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var hops = 0

    var body: some View {
        FillingIcon(tab: tab, fill: isChosen ? 1 : 0, spreads: !reducesMotion)
            .frame(width: 28, height: 28)
            .foregroundStyle(Color.primary)  // A canvas draws nothing with the plain style in the glass bar.
            .opacity(isChosen ? 1 : 0.55)
            .animation(.smooth(duration: 0.4), value: isChosen)
            .keyframeAnimator(initialValue: 0.0, trigger: hops) { icon, hop in
                move(icon, by: hop)
            } keyframes: { _ in
                CubicKeyframe(1, duration: 0.14)
                CubicKeyframe(-0.45, duration: 0.15)
                SpringKeyframe(0, duration: 0.35, spring: .bouncy)
            }
            .onChange(of: isChosen) { if isChosen && !reducesMotion { hops += 1 } }
    }

    /// The house jumps, the camera looks around, the thermometer sways and the play button swells.
    @ViewBuilder
    private nonisolated func move(_ icon: some View, by hop: Double) -> some View {
        switch tab {
        case .home: icon.scaleEffect(x: 1 - 0.1 * hop, y: 1 + 0.14 * hop, anchor: .bottom).offset(y: min(-3 * hop, 0))
        case .cameras: icon.rotationEffect(.degrees(-14 * hop))
        case .climate: icon.rotationEffect(.degrees(14 * hop), anchor: .bottom)
        case .media: icon.scaleEffect(1 + 0.18 * hop)
        }
    }
}

#Preview {
    @Previewable @State var chosen = AppTab.home
    HStack(spacing: 32) {
        ForEach(AppTab.allCases) { tab in
            TabBarIcon(tab: tab, isChosen: tab == chosen).onTapGesture { chosen = tab }
        }
    }
}
