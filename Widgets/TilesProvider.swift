import AppIntents
import WidgetKit

struct TilesProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> TilesEntry {
        entry(for: .demo, isLive: true, showing: ChooseTiles(), in: context)
    }

    /// Shown in the gallery, so it can't wait for the house.
    func snapshot(for choice: ChooseTiles, in context: Context) async -> TilesEntry {
        entry(for: WidgetHouse().known ?? .demo, isLive: context.isPreview, showing: choice, in: context)
    }

    /// The system decides how often to really ask again. Every tap asks at once.
    func timeline(for choice: ChooseTiles, in context: Context) async -> Timeline<TilesEntry> {
        let house = WidgetHouse()
        let current = try? await house.current()
        let entry = entry(for: current ?? house.known, isLive: current != nil, showing: choice, in: context)
        return Timeline(entries: [entry], policy: .after(.now + 15 * 60))
    }

    private func entry(for house: House?, isLive: Bool, showing choice: ChooseTiles, in context: Context) -> TilesEntry {
        let tiles = house?.tiles(
            rooms: (choice.rooms ?? []).map(\.id), scenes: (choice.scenes ?? []).map(\.id),
            limit: context.family == .systemSmall ? 4 : 8
        )
        return TilesEntry(tiles: tiles ?? [], isLive: isLive)
    }
}
