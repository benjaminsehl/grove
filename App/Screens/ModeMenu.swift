import SwiftUI

/// Chooses what the thermostat may do: heat, cool, both or nothing.
struct ModeMenu: View {
    let climate: Climate
    @Environment(HouseStore.self) private var store

    var body: some View {
        if let setting = climate.setting {
            Menu {
                Picker("Mode", selection: Binding { setting.mode } set: { store.setMode($0, of: climate) }) {
                    ForEach(ClimateSetting.Mode.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                }
            } label: {
                Text(setting.mode.rawValue.capitalized)
            }
            .accessibilityLabel("\(climate.name) mode, \(setting.mode.rawValue)")
        }
    }
}
