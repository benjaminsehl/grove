import SwiftUI

/// One light as a bar. The name of a light with colours opens them.
struct LightTile: View {
    let light: Light
    @Environment(HouseStore.self) private var store
    @State private var isOpen = false

    var body: some View {
        LightBar(
            name: light.name, spokenName: light.name, lights: [light], status: light.state.text,
            onOpen: light.colors.isEmpty || light.state == .unreachable ? nil : { isOpen = true }
        ) { store.toggle(light) }
        .popover(isPresented: $isOpen) { LightView(light: light) }
    }
}
