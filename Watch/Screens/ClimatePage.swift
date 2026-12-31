import SwiftUI

/// The thermostat, or every heater in a house without one.
struct ClimatePage: View {
    @Environment(HouseStore.self) private var store

    var body: some View {
        if let thermostat = store.house?.climate.first(where: { $0.kind == .thermostat }) {
            HeaterPage(id: thermostat.id, showsOthers: true)
        } else {
            HeatersPage()
        }
    }
}

#Preview {
    NavigationStack { ClimatePage() }.modifier(DemoPreview())
}
