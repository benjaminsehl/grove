import SwiftUI

/// The main thermostat: how warm it is, the mode, and the temperatures that mode uses.
struct ThermostatCard: View {
    let climate: Climate
    @Environment(HouseStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(climate.current?.degrees ?? "–").font(.system(size: 44, weight: .semibold))
                Text("\(climate.name), \(climate.status.lowercased())").font(.subheadline).foregroundStyle(.secondary)
            }
            if let setting = climate.setting {
                modePicker(setting.mode)
                temperatures(setting)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .cardBackground()
    }

    private func modePicker(_ mode: ClimateSetting.Mode) -> some View {
        Picker("Mode", selection: Binding { mode } set: { store.setMode($0, of: climate) }) {
            ForEach(ClimateSetting.Mode.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
        }
        .pickerStyle(.segmented)
        .controlSize(.large)
    }

    @ViewBuilder
    private func temperatures(_ setting: ClimateSetting) -> some View {
        let gap = setting.mode == .auto ? ClimateSetting.smallestGap : 0
        if let warmTo = setting.warmTo, setting.mode == .auto || setting.mode == .heat {
            let warmest = setting.mode == .auto ? (setting.coolTo ?? climate.range.upperBound) - gap : climate.range.upperBound
            row("Warm to", warmTo, in: climate.range.lowerBound...max(warmest, climate.range.lowerBound)) {
                store.setTemperature(of: climate.id, warmTo: $0)
            }
        }
        if let coolTo = setting.coolTo, setting.mode == .auto || setting.mode == .cool {
            let coolest = setting.mode == .auto ? (setting.warmTo ?? climate.range.lowerBound) + gap : climate.range.lowerBound
            row("Cool to", coolTo, in: min(coolest, climate.range.upperBound)...climate.range.upperBound) {
                store.setTemperature(of: climate.id, coolTo: $0)
            }
        }
    }

    private func row(
        _ title: String, _ value: Double, in range: ClosedRange<Double>, onChange: @escaping (Double) -> Void
    ) -> some View {
        HStack {
            Text(title).font(.body.weight(.semibold))
            Spacer()
            TemperatureStepper(name: title, value: value, range: range, step: climate.step, onChange: onChange)
        }
    }
}
