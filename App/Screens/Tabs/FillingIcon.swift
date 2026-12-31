import SwiftUI

/// An icon somewhere between its outline and its filled form.
struct FillingIcon: View, Animatable {
    let tab: AppTab
    /// 0 is the outline and 1 is filled.
    var fill: Double
    /// Whether the fill spreads out from the middle. Otherwise it fades in.
    let spreads: Bool

    nonisolated var animatableData: Double {
        get { fill }
        set { fill = newValue }
    }

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / IconPaths.size, y: size.height / IconPaths.size)
            let paths = IconPaths(tab: tab, fill: fill)
            let line = StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round)
            context.stroke(paths.outline, with: .foreground, style: line)
            context.stroke(paths.detail, with: .foreground, style: line)

            guard fill > 0 else { return }
            // Where the fill has reached, the detail turns from a line into a gap.
            if spreads { context.clip(to: paths.spread) } else { context.opacity = min(max(fill, 0), 1) }
            context.fill(paths.outline, with: .foreground)
            context.blendMode = .destinationOut
            context.fill(paths.detail, with: .color(.black))
            context.stroke(paths.detail, with: .color(.black), style: line)
        }
    }
}
