import SwiftUI

/// Chooses what the timeline leaves out, among the kinds that there are.
struct EventFilterMenu: View {
    let kinds: [CameraEvent.Kind]
    @Binding var filter: EventFilter

    var body: some View {
        Menu("Filter", systemImage: filter.hidden.isEmpty ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill") {
            ForEach(kinds, id: \.self) { kind in
                Toggle(kind.name, systemImage: kind.symbol, isOn: Binding { filter.shows(kind) } set: { filter.show(kind, $0) })
            }
        }
        .menuActionDismissBehavior(.disabled)
    }
}
