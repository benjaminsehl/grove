import WidgetKit

/// Hands news to the complication, which runs outside the app.
enum WatchFace {
    static func show(_ glance: HouseGlance) {
        GlanceArchive().save(glance)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
