import SwiftUI

struct SceneButton: View {
    let scene: HouseScene
    let now: Date
    @Environment(HouseStore.self) private var store
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            store.run(scene)
        } label: {
            Label { title } icon: { Image(systemName: scene.symbol) }
                .font(.callout.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                .padding(.horizontal, 16)
                .cardBackground()
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact, trigger: taps)
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(scene.name)
            if let lastRun = scene.lastRunText(at: now) {
                Text(lastRun)
                    .font(.caption)
                    .foregroundStyle(scene.lastRun?.isJustNow(at: now) == true ? AnyShapeStyle(.ember) : AnyShapeStyle(.secondary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }
}
