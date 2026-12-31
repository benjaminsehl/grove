import SwiftUI

/// The thermostat, heated floors, baseboards and fans that heat.
struct HeatersPage: View {
    @Environment(HouseStore.self) private var store

    var body: some View {
        List(store.house?.heaters ?? []) { HeaterRow(heater: $0) }
            .navigationTitle("Heating")
    }
}

#Preview {
    NavigationStack { HeatersPage() }.modifier(DemoPreview())
}
