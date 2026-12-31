import SwiftUI

/// Every light, fan, heater and scene of a room.
struct DevicesPage: View {
    let room: Room.ID
    @Environment(HouseStore.self) private var store

    var body: some View {
        if let house = store.house, let room = house.room(room) {
            List {
                // Beside the time, a long name would be cut off on a small Watch.
                Section(room.name) {
                    ForEach(room.lights, content: lightRow)
                    ForEach(room.fans, content: fanRow)
                    ForEach(house.climate(in: room)) { HeaterRow(heater: $0) }
                    ForEach(room.scenes, content: sceneRow)
                }
            }
        }
    }

    private func sceneRow(_ scene: HouseScene) -> some View {
        Button(scene.name, systemImage: scene.symbol) { store.run(scene) }
    }

    private func lightRow(_ light: Light) -> some View {
        SwitchRow(
            name: light.name, status: light.state.text, symbol: "lightbulb.fill", isOn: light.state.isOn,
            isReachable: light.state != .unreachable, page: light.isDimmable ? .light(light.id) : nil
        ) {
            store.toggle(light)
        }
    }

    private func fanRow(_ fan: Fan) -> some View {
        SwitchRow(
            name: fan.name, status: fan.status, symbol: "fan.fill", isOn: fan.isOn,
            isReachable: fan.state != .unreachable, page: fan.speedStep == nil ? nil : .fan(fan.id)
        ) {
            store.set(.power(!fan.isOn), on: fan)
        }
    }
}

#Preview {
    NavigationStack { DevicesPage(room: "kitchen") }.modifier(DemoPreview())
}
