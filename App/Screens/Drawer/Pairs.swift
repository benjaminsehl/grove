import SwiftUI

/// Two to a row. One that is left over gets a whole row.
struct Pairs<Item: Identifiable, Tile: View>: View {
    let items: [Item]
    @ViewBuilder let tile: (Item) -> Tile

    var body: some View {
        if !items.isEmpty {
            VStack(spacing: DrawerSize.gap) {
                ForEach(rows) { row in
                    HStack(spacing: DrawerSize.gap) { ForEach(row.items, content: tile) }
                }
            }
        }
    }

    private struct Row: Identifiable {
        let items: [Item]
        var id: Item.ID? { items.first?.id }
    }

    private var rows: [Row] {
        stride(from: 0, to: items.count, by: 2).map { Row(items: Array(items[$0..<min($0 + 2, items.count)])) }
    }
}
