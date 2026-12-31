import WidgetKit

/// Shows the last glance until it is too old. The Watch app asks for a new timeline whenever it has news.
struct GlanceProvider: TimelineProvider {
    func placeholder(in context: Context) -> GlanceEntry {
        GlanceEntry(date: .now, glance: HouseGlance(.demo))
    }

    func getSnapshot(in context: Context, completion: @escaping (GlanceEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : GlanceEntry(date: .now, glance: recent))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GlanceEntry>) -> Void) {
        let glance = recent
        var entries = [GlanceEntry(date: .now, glance: glance)]
        if let glance { entries.append(GlanceEntry(date: glance.expires, glance: nil)) }
        completion(Timeline(entries: entries, policy: .never))
    }

    private var recent: HouseGlance? {
        GlanceArchive().load().flatMap { $0.expires > .now ? $0 : nil }
    }
}
