import SwiftUI

/// One heated floor or baseboard: the temperature to warm to, and how warm it has been today.
struct HeaterView: View {
    let id: Climate.ID
    @Environment(HouseStore.self) private var store

    var body: some View {
        let climate = store.house?.heaters.first { $0.id == id }
        ScrollView {
            if let climate {
                controls(for: climate)
                    .frame(maxWidth: 420)
                    .frame(maxWidth: .infinity)
                    .padding()
            }
        }
        .background(.backdrop)
        .navigationTitle(climate.map(title) ?? "")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func controls(for climate: Climate) -> some View {
        VStack(spacing: 24) {
            state(of: climate)
            if climate.canSwitch {
                PowerButton(isOn: climate.setting?.mode != .off) { store.setMode($0 ? .heat : .off, of: climate) }
            }
            HeaterDay(climate: climate, hasCard: true)
        }
    }

    private func state(of climate: Climate) -> some View {
        VStack(spacing: 8) {
            if let setting = climate.setting, setting.mode != .off, let warmTo = setting.warmTo {
                TemperatureStepper(
                    name: "Warm to", value: warmTo, range: climate.range, step: climate.step, isLarge: true
                ) {
                    store.setTemperature(of: id, warmTo: $0)
                }
                Text(climate.detail).font(.subheadline).foregroundStyle(.secondary)
            } else {
                Text(climate.status).font(.system(size: 60, weight: .bold))
                if climate.setting != nil, let current = climate.current {
                    Text("\(current.degrees) now").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if let trouble = climate.staleness(at: .now) ?? climate.refusal(at: .now, weather: store.house?.outdoors?.day) {
                Text(trouble).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 24)
    }

    private func title(of climate: Climate) -> String {
        switch climate.kind {
        case .floor: "\(climate.name) floor"
        case .baseboard: "\(climate.name) baseboard"
        case .thermostat, .fan: climate.name
        }
    }
}

#Preview {
    NavigationStack { HeaterView(id: "theatre.heat") }
        .modifier(DemoPreview())
}
