import SwiftUI

/// One fan or purifier: its speed, how it runs, and the air it measures.
struct FanView: View {
    let id: Fan.ID
    @Environment(HouseStore.self) private var store

    var body: some View {
        let room = store.house?.rooms.first { $0.fans.contains { $0.id == id } }
        ScrollView {
            if let fan = room?.fans.first(where: { $0.id == id }) {
                VStack(spacing: 24) {
                    state(of: fan)
                    controls(for: fan).disabled(fan.state == .unreachable)
                    readings(of: fan)
                }
                .frame(maxWidth: 420)
                .frame(maxWidth: .infinity)
                .padding()
            }
        }
        .background(.backdrop)
        .navigationTitle(room.flatMap { room in store.house?.name(of: id).map { "\(room.name) \($0)" } } ?? "")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func state(of fan: Fan) -> some View {
        VStack(spacing: 8) {
            Text(fan.status).font(.system(size: 60, weight: .bold)).minimumScaleFactor(0.5).lineLimit(1)
            if let current = fan.heater?.current {
                Text("Room is \(current.degrees)").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 24)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func controls(for fan: Fan) -> some View {
        if fan.speedStep != nil {
            VStack(spacing: 4) {
                LabeledContent("Speed", value: fan.speedText)
                LevelSlider(name: "Fan speed", level: fan.speed ?? 0) { store.setSpeed(of: fan, to: $0) }
            }
        }
        if !fan.presets.isEmpty {
            Picker("How it runs", selection: Binding { fan.isOn ? fan.preset : nil } set: { preset in
                if let preset { store.set(.preset(preset), on: fan) }
            }) {
                ForEach(fan.presets, id: \.self) { Text($0.capitalized).tag(Optional($0)) }
            }
            .pickerStyle(.segmented)
            .controlSize(.large)
        }
        if fan.isOn, let heater = fan.heater, let setting = heater.setting, setting.mode != .off {
            heating(heater, setting)
        }
        PowerButton(isOn: fan.isOn) { store.set(.power($0), on: fan) }
    }

    /// Cool is plain moving air. Heat warms the room up to a temperature.
    @ViewBuilder
    private func heating(_ heater: Climate, _ setting: ClimateSetting) -> some View {
        Picker("Air", selection: Binding { setting.mode } set: { store.setMode($0, of: heater) }) {
            ForEach([ClimateSetting.Mode.cool, .heat], id: \.self) { Text($0.rawValue.capitalized).tag($0) }
        }
        .pickerStyle(.segmented)
        .controlSize(.large)
        if setting.mode == .heat, let warmTo = setting.warmTo {
            HStack {
                Text("Warm to").font(.body.weight(.semibold))
                Spacer()
                TemperatureStepper(name: "Warm to", value: warmTo, range: heater.range, step: heater.step) {
                    store.setTemperature(of: heater.id, warmTo: $0)
                }
            }
        }
    }

    @ViewBuilder
    private func readings(of fan: Fan) -> some View {
        if fan.air != nil || fan.filterLeft != nil {
            VStack(spacing: 14) {
                if let air = fan.air { LabeledContent("Air", value: air) }
                if let left = fan.filterLeft { LabeledContent("Filter", value: "\(left.percent) left") }
            }
            .padding(16)
            .cardBackground()
        }
    }
}

#Preview {
    NavigationStack { FanView(id: "gym.fan") }
        .modifier(DemoPreview())
}
