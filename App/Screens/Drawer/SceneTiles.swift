import SwiftUI

/// The scenes for the whole house as buttons, with those for the time of day first.
struct SceneTiles: View {
    enum Part {
        case first, others, all
    }

    let house: House
    var part = Part.all
    @Environment(\.dynamicTypeSize) private var textSize
    /// How tall each name is, which depends on how many lines it takes.
    @State private var nameHeights: [HouseScene.ID: CGFloat] = [:]

    /// How many fit in the closed drawer.
    private static let firstCount = 4
    private static let gap: CGFloat = 8

    var body: some View {
        // The order changes with the time of day.
        TimelineView(.everyMinute) { context in
            let scenes = scenes(at: context.date)
            LazyVGrid(columns: columns, spacing: Self.gap) {
                ForEach(Array(scenes.enumerated()), id: \.element.id) { index, scene in
                    SceneTile(scene: scene, nameHeight: nameHeight(inRowOf: index, of: scenes)) { nameHeights[scene.id] = $0 }
                }
            }
        }
    }

    private var columnCount: Int { textSize.isAccessibilitySize ? 2 : 4 }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: Self.gap), count: columnCount)
    }

    /// The tallest name in the row. With that much room for each, symbols line up and every tile is centered.
    private func nameHeight(inRowOf index: Int, of scenes: [HouseScene]) -> CGFloat? {
        let start = index - index % columnCount
        return scenes[start..<min(start + columnCount, scenes.count)].compactMap { nameHeights[$0.id] }.max()
    }

    private func scenes(at date: Date) -> [HouseScene] {
        let scenes = house.everydayScenes(at: date)
        return switch part {
        case .first: Array(scenes.prefix(Self.firstCount))
        case .others: Array(scenes.dropFirst(Self.firstCount))
        case .all: scenes
        }
    }
}

private struct SceneTile: View {
    let scene: HouseScene
    /// The room its name gets.
    let nameHeight: CGFloat?
    /// Gets the room that its name needs.
    let onMeasure: (CGFloat) -> Void
    @Environment(HouseStore.self) private var store
    @State private var taps = 0
    @ScaledMetric(relativeTo: .title3) private var symbolHeight: CGFloat = 26
    @ScaledMetric(relativeTo: .caption) private var nameSize: CGFloat = 12

    var body: some View {
        Button {
            taps += 1
            store.run(scene)
        } label: {
            VStack(spacing: 5) {
                Image(systemName: scene.symbol)
                    .font(.title3)
                    .foregroundStyle(isRunning ? AnyShapeStyle(.ember) : AnyShapeStyle(.primary))
                    .frame(height: symbolHeight)
                name
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onMeasure($0) }
                    .frame(height: nameHeight, alignment: .top)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: DrawerSize.scene)
            .cardBackground()
            .overlay { if isRunning { MovingOutline() } }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityValue(isRunning ? "Starting" : "")
        .sensoryFeedback(.impact, trigger: taps)
    }

    /// Shrinks a little before it takes a second line, which would move every symbol in the row up.
    private var name: some View {
        ViewThatFits(in: .horizontal) {
            name(scaledBy: 1)
            name(scaledBy: 0.93)
            name(scaledBy: 0.86)
            name(scaledBy: 0.8)
            name(scaledBy: 1).lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.center)
        }
    }

    private func name(scaledBy scale: CGFloat) -> some View {
        Text(scene.name).font(.system(size: nameSize * scale, weight: .semibold))
    }

    private var isRunning: Bool { scene.isRunning == true }
}

/// A light that goes around a tile while its scene starts.
private struct MovingOutline: View {
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    /// How many seconds it takes to go around.
    private static let round: Double = 1.6

    var body: some View {
        TimelineView(.animation(paused: reducesMotion)) { context in
            let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Self.round) / Self.round
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(
                    AngularGradient(
                        colors: reducesMotion ? [.glow] : [.glow.opacity(0.15), .glow], center: .center, angle: .degrees(turn * 360)
                    ),
                    lineWidth: 2.5
                )
        }
        .accessibilityHidden(true)
    }
}
