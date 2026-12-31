import WidgetKit

struct LockScreenEntry: TimelineEntry {
    var date = Date.now
    let fact: GlanceFact
    /// Nil when there is no recent news.
    let glance: HouseGlance?
}
