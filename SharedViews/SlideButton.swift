import SwiftUI

/// A button that needs a slide all the way across. Letting go early puts it back.
struct SlideButton: View {
    let title: String
    /// What VoiceOver calls it, because sliding isn't possible there.
    let action: String
    let onSlide: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @State private var offset: CGFloat = 0

    #if os(watchOS)
    private static let knob: CGFloat = 40
    #else
    private static let knob: CGFloat = 56
    #endif
    private static let margin: CGFloat = 4
    static let height = knob + margin * 2

    var body: some View {
        GeometryReader { proxy in
            let travel = proxy.size.width - Self.knob - Self.margin * 2
            ZStack(alignment: .leading) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .opacity(1 - offset / max(travel, 1))
                    .frame(maxWidth: .infinity)
                    .padding(.leading, Self.knob + Self.margin)
                    .padding(.trailing, Self.margin * 2)
                Image(systemName: "chevron.right")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.black)
                    .frame(width: Self.knob, height: Self.knob)
                    .background(isEnabled ? AnyShapeStyle(.glow) : AnyShapeStyle(.wall), in: .circle)
                    .modifier(SlideAcross(offset: $offset, travel: travel, onSlide: onSlide))
                    .padding(Self.margin)
            }
        }
        .frame(height: Self.height)
        .modifier(CardBackground(shape: .capsule))
        .accessibilityElement()
        .accessibilityLabel(action)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default) { if isEnabled { onSlide() } }
    }
}
