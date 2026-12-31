import WidgetKit

struct HouseEntry: TimelineEntry {
    var date = Date.now
    /// Nil when there is no floor to draw yet.
    let floor: Floor?
    /// Nil when there is no recent news, and the floor is only as it was last seen.
    let glance: HouseGlance?
}
