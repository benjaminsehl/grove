import SwiftUI

/// One light up close: how bright it is, and its colour. It rises over the room, so the picture stays in view.
struct LightView: View {
    let light: Light
    @Environment(HouseStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text(light.name).font(.title2.weight(.semibold))
                Spacer()
                Button("Close", systemImage: "xmark") { dismiss() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .tint(.primary)
            }
            HStack {
                Text(light.state.text).font(.system(size: 44, weight: .bold)).minimumScaleFactor(0.5).lineLimit(1)
                Spacer()
                Toggle(light.name, isOn: Binding { light.state.isOn } set: { _ in store.toggle(light) })
                    .labelsHidden()
                    .sensoryFeedback(.selection, trigger: light.state.isOn)
            }
            LightSlider(name: "\(light.name) brightness", lights: [light], level: light.state.brightness ?? 0)
            ColorSwatches(light: light)
        }
        .disabled(light.state == .unreachable)
        .padding(24)
        .frame(minWidth: 340)
        .presentationDetents([.height(300)])
        .presentationBackgroundInteraction(.enabled)
    }
}

#Preview {
    LightView(light: Light(
        id: "living.lamp", name: "Reading Lamp", isDimmable: true, state: .on(brightness: 0.6),
        colors: LightColor.allCases, color: .warm
    ))
        .modifier(DemoPreview())
}
