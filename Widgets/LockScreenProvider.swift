import AppIntents
import WidgetKit

struct LockScreenProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> LockScreenEntry {
        LockScreenEntry(fact: .lights, glance: HouseGlance(.demo))
    }

    /// Shown in the gallery, so it can't wait for the house.
    func snapshot(for choice: ChooseFact, in context: Context) async -> LockScreenEntry {
        let house = WidgetHouse().known ?? .demo
        return LockScreenEntry(fact: choice.fact, glance: context.isPreview ? HouseGlance(house) : nil)
    }

    /// The system can be late to ask again, so a glance that gets too old goes away by itself.
    func timeline(for choice: ChooseFact, in context: Context) async -> Timeline<LockScreenEntry> {
        let glance = (try? await WidgetHouse().current()).map { HouseGlance($0) }
        var entries = [LockScreenEntry(fact: choice.fact, glance: glance)]
        if let glance { entries.append(LockScreenEntry(date: glance.expires, fact: choice.fact, glance: nil)) }
        return Timeline(entries: entries, policy: .after(.now + 15 * 60))
    }
}
