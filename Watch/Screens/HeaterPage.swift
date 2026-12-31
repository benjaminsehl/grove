import SwiftUI

/// The temperature a heater goes for, set with the Crown. In auto there are two, and a tap chooses which one it turns.
struct HeaterPage: View {
    let id: Climate.ID
    var showsOthers = false
    @Environment(HouseStore.self) private var store
    @State private var side = ClimateSetting.Side.warm
    @State private var isChoosingMode = false

    var body: some View {
        if let heater = store.house?.heaters.first(where: { $0.id == id }) {
            temperature(of: heater)
                .corners { buttons(heater) }
                .containerBackground(for: .navigation) { glow(of: heater) }
                .confirmationDialog(heater.name, isPresented: $isChoosingMode) {
                    ForEach(modes(of: heater), id: \.self) { mode in
                        Button(mode.rawValue.capitalized) { store.setMode(mode, of: heater) }
                    }
                }
        }
    }

    @ViewBuilder
    private func temperature(of heater: Climate) -> some View {
        if let side = heater.setting?.side(preferring: side), let target = heater.setting?.temperature(side) {
            CrownValue(level: target, range: heater.range(of: side), step: heater.step, onChange: { change(side, to: $0) }) { target in
                VStack(spacing: 6) {
                    BigValue(text: target.degrees, name: heater.name, detail: heater.detail)
                    if heater.setting?.mode == .auto { choices(of: heater) }
                }
            }
            // The Crown starts again from the other temperature.
            .id(side)
        } else {
            BigValue(text: heater.current?.degrees ?? "–", name: heater.name, detail: heater.status)
        }
    }

    @ViewBuilder
    private func buttons(_ heater: Climate) -> some View {
        if heater.canSwitch { CornerButton(name: "Mode", symbol: symbol(of: heater)) { isChoosingMode = true } }
        Spacer()
        if showsOthers { CornerLink(name: "All heating", symbol: "list.bullet", page: .heaters) }
    }

    private func change(_ side: ClimateSetting.Side, to temperature: Double) {
        store.setTemperature(of: id, warmTo: side == .warm ? temperature : nil, coolTo: side == .cool ? temperature : nil)
    }

    private func choices(of heater: Climate) -> some View {
        HStack(spacing: 6) {
            choice("Heat", .warm, of: heater)
            choice("Cool", .cool, of: heater)
        }
        .padding(.horizontal, 8)
    }

    private func choice(_ title: String, _ choice: ClimateSetting.Side, of heater: Climate) -> some View {
        Button { side = choice } label: {
            Text("\(title) \(heater.setting?.temperature(choice)?.degrees ?? "–")")
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(side == choice ? .black : .white)
                .padding(.horizontal, 7)
                .frame(maxWidth: .infinity, minHeight: 32)
                .background(side == choice ? Color.glow : .raisedCard, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) to \(heater.setting?.temperature(choice)?.degrees ?? "–")")
        .accessibilityAddTraits(side == choice ? .isSelected : [])
    }

    private func modes(of heater: Climate) -> [ClimateSetting.Mode] {
        if heater.kind == .thermostat { return ClimateSetting.Mode.allCases }
        return heater.setting?.mode == .off ? [.heat] : [.off]
    }

    private func symbol(of heater: Climate) -> String {
        switch heater.setting?.mode {
        case .auto: "arrow.up.arrow.down"
        case .heat: "flame.fill"
        case .cool: "snowflake"
        case .off, nil: "power"
        }
    }

    private func glow(of heater: Climate) -> some View {
        let color: Color = switch heater.activity {
        case .heating: .orange
        case .cooling: .blue
        case nil: .wall
        }
        return EllipticalGradient(colors: [color.opacity(0.45), .black])
    }
}

#Preview {
    NavigationStack { HeaterPage(id: "main.heat", showsOthers: true) }.modifier(DemoPreview())
}
