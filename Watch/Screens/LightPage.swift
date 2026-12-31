import SwiftUI

/// One light, dimmed with the Crown.
struct LightPage: View {
    let id: Light.ID
    @Environment(HouseStore.self) private var store

    var body: some View {
        if let light = store.house?.lights.first(where: { $0.id == id }) {
            LightCrown(lights: [light], level: light.state.isOn ? light.state.brightness ?? 1 : 0) {
                BigValue(text: $0 > 0 ? $0.percent : "Off", detail: light.name)
            }
            .corners {
                CornerButton(name: light.name, symbol: "power", isOn: light.state.isOn) { store.toggle(light) }
                Spacer()
            }
        }
    }
}
