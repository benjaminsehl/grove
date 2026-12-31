import SwiftUI

/// What needs someone, on any floor: a door, the car or an appliance. Nothing when all is well.
struct HouseNews: View {
    let house: House
    @Environment(HouseStore.self) private var store

    var body: some View {
        TimelineView(.everyMinute) { context in
            let items = items(at: context.date)
            VStack(alignment: .leading, spacing: 4) {
                if items.count > 2 {
                    label(Item(text: "\(items.count) things need you", symbol: "bell.fill"))
                } else {
                    ForEach(items, id: \.text, content: label)
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.ember)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
    }

    private struct Item {
        let text: String
        let symbol: String
    }

    private func label(_ item: Item) -> some View {
        Label(item.text, systemImage: item.symbol)
    }

    private func items(at now: Date) -> [Item] {
        let doors = house.doors.filter { $0.needsYou || store.isPending($0.id) }.map { item($0, at: now) }
        let car = house.car.flatMap { car in
            car.troubleText.map { Item(text: "\(car.title) \($0)", symbol: car.symbol) }
        }
        let appliances = house.appliances.filter(\.needsYou).map {
            Item(text: "\($0.kind.name) \($0.shortStatus.lowercased())", symbol: $0.kind.symbol)
        }
        let alarm = house.alarm.flatMap { $0.needsYou ? Item(text: "Someone’s inside", symbol: "exclamationmark.shield.fill") : nil }
        return [alarm].compactMap(\.self) + doors + [car].compactMap(\.self) + appliances
    }

    /// Such as "Front Door unlocked since 7:40 PM".
    private func item(_ door: Door, at now: Date) -> Item {
        let isMoving = store.isPending(door.id)
        let status = "\(door.name) \(door.status(isMoving: isMoving).lowercased())"
        let since = isMoving ? nil : door.since.map { $0.isJustNow(at: now) ? "just now" : "since \($0.moment(at: now))" }
        return Item(text: [status, since].compactMap(\.self).joined(separator: " "), symbol: door.symbol(isMoving: isMoving))
    }
}
