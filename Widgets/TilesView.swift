import SwiftUI
import WidgetKit

struct TilesView: View {
    let entry: TilesEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if entry.tiles.isEmpty {
            Text("Open Grove to see your rooms here")
                .font(.footnote.weight(.semibold))
                .multilineTextAlignment(.center)
                .padding()
        } else {
            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                ForEach(rows.indices, id: \.self) { row($0) }
            }
            .padding(10)
        }
    }

    private func row(_ index: Int) -> some View {
        GridRow {
            ForEach(rows[index]) { TileButton(tile: $0, isLive: entry.isLive) }
        }
    }

    private var rows: [[HouseTile]] {
        let columns = family == .systemSmall ? 2 : 4
        return stride(from: 0, to: entry.tiles.count, by: columns).map {
            Array(entry.tiles[$0..<min($0 + columns, entry.tiles.count)])
        }
    }
}
