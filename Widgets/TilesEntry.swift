import WidgetKit

struct TilesEntry: TimelineEntry {
    let date = Date.now
    let tiles: [HouseTile]
    /// Whether the lights are as the house reported them just now.
    let isLive: Bool
}
