import AppIntents
import WidgetKit

struct HouseProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> HouseEntry {
        HouseEntry(floor: drawnFloor(ChooseFloor(), of: .demo), glance: HouseGlance(.demo))
    }

    /// Shown in the gallery, so it can't wait for the house.
    func snapshot(for choice: ChooseFloor, in context: Context) async -> HouseEntry {
        let house = WidgetHouse().known ?? .demo
        return HouseEntry(floor: drawnFloor(choice, of: house), glance: context.isPreview ? HouseGlance(house) : nil)
    }

    /// The system can be late to ask again, so a picture that gets too old says that it is.
    func timeline(for choice: ChooseFloor, in context: Context) async -> Timeline<HouseEntry> {
        let house = WidgetHouse()
        let current = try? await house.current()
        let floor = (current ?? house.known).flatMap { drawnFloor(choice, of: $0) }
        let glance = current.map { HouseGlance($0) }
        var entries = [HouseEntry(floor: floor, glance: glance)]
        if let glance { entries.append(HouseEntry(date: glance.expires, floor: floor, glance: nil)) }
        return Timeline(entries: entries, policy: .after(.now + 15 * 60))
    }

    private func drawnFloor(_ choice: ChooseFloor, of house: House) -> Floor? {
        FloorPlans.house?.floor(choice.floor?.id, of: house)
    }
}
