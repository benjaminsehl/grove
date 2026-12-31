import SwiftUI

/// The top of the Climate page: how warm the house is, what the thermostat is doing, and the temperature to keep.
struct ClimateHeader: View {
    let climate: Climate
    @Environment(HouseStore.self) private var store

    var body: some View {
        TimelineView(.everyMinute) { context in
            let staleness = climate.staleness(at: context.date)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(climate.current?.degrees ?? "–")
                        .font(.system(size: 80, weight: .semibold))
                        .tracking(-3)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(staleness == nil ? .primary : .secondary)
                        .contentTransition(.numericText())
                    Spacer(minLength: 8)
                    stepper
                }
                Text(staleness ?? climate.refusal(at: context.date, weather: store.house?.outdoors?.day) ?? doing).font(.body.weight(.medium))
                if let degrees = store.house?.outdoors?.degrees {
                    Text("\(degrees.degrees) outside").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var doing: String {
        guard let setting = climate.setting else { return "Offline" }
        switch (climate.activity, setting.mode) {
        case (_, .off): return "Off"
        case (.heating, _): return "Heating to \(setting.warmTo?.degrees ?? "–")"
        case (.cooling, _): return "Cooling to \(setting.coolTo?.degrees ?? "–")"
        case (nil, .cool): return "Keeping it under \(setting.coolTo?.degrees ?? "–")"
        case (nil, _): return "Keeping it at \(setting.warmTo?.degrees ?? "–") or warmer"
        }
    }

    /// One stepper, for the side that matters now: cooling on hot days, and heating otherwise.
    @ViewBuilder
    private var stepper: some View {
        if let setting = climate.setting {
            if let coolTo = setting.coolTo, isCooling(setting) {
                let coolest = setting.mode == .auto ? setting.warmTo.map { $0 + ClimateSetting.smallestGap } : nil
                TemperatureStepper(
                    name: "Cool to", value: coolTo,
                    range: min(coolest ?? climate.range.lowerBound, climate.range.upperBound)...climate.range.upperBound,
                    step: climate.step
                ) { store.setTemperature(of: climate.id, coolTo: $0) }
            } else if let warmTo = setting.warmTo, setting.mode == .heat || setting.mode == .auto {
                let warmest = setting.mode == .auto ? setting.coolTo.map { $0 - ClimateSetting.smallestGap } : nil
                TemperatureStepper(
                    name: "Warm to", value: warmTo,
                    range: climate.range.lowerBound...max(warmest ?? climate.range.upperBound, climate.range.lowerBound),
                    step: climate.step
                ) { store.setTemperature(of: climate.id, warmTo: $0) }
            }
        }
    }

    private func isCooling(_ setting: ClimateSetting) -> Bool {
        switch setting.mode {
        case .cool: true
        case .auto: climate.activity == .cooling || (climate.activity == nil && store.house?.outdoors?.day == .hot)
        case .heat, .off: false
        }
    }
}
