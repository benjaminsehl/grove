import WidgetKit

struct GlanceEntry: TimelineEntry {
    let date: Date
    /// Nil when there is no recent news.
    let glance: HouseGlance?
}
