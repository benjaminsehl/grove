import SwiftUI

/// The house's alarm in one row, with its button.
struct AlarmBar: View {
    let alarm: Alarm
    @Environment(HouseStore.self) private var store
    @State private var maybeStillIn: Alarm.Sight?
    /// Whether the button has said Arm, or Disarm, for a moment. Until then a second tap would undo the first.
    @State private var isSettled = false

    var body: some View {
        ControlBar(symbol: symbol, name: name, detail: detail, needsYou: alarm.needsYou) {
            if let lights = alarm.lights, alarm.state != .unreachable, !alarm.needsYou { AlarmLightsButton(lights: lights) }
            if alarm.state != .unreachable {
                button
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .disabled(store.status != .live || store.isPending(alarm.id))
                    .allowsHitTesting(isSettled)
                    .task(id: alarm.state == .off) {
                        isSettled = false
                        try? await Task.sleep(for: .seconds(1))
                        if !Task.isCancelled { isSettled = true }
                    }
            }
        }
        .confirmationDialog(
            "Is someone home?", isPresented: Binding { maybeStillIn != nil } set: { if !$0 { maybeStillIn = nil } },
            titleVisibility: .visible, presenting: maybeStillIn
        ) { _ in
            Button("Arm") { store.turnOn(alarm) }
        } message: { sight in
            Text("\(sight.room), \(sight.time.formatted(.relative(presentation: .named)))")
        }
    }

    @ViewBuilder
    private var button: some View {
        if alarm.state == .off {
            Button("Arm") {
                maybeStillIn = alarm.maybeStillIn(at: .now)
                if maybeStillIn == nil { store.turnOn(alarm) }
            }
            .buttonStyle(.bordered)
        } else {
            Button("Disarm") { store.turnOff(alarm) }
                .buttonStyle(.borderedProminent)
                .tint(.glow)
                .foregroundStyle(.black)
        }
    }

    private var symbol: String {
        switch alarm.state {
        case .off, .leaving: "shield"
        case .on: "shield.fill"
        case .noticed, .sounding: "exclamationmark.shield.fill"
        case .unreachable: "shield.slash"
        }
    }

    private var name: String {
        switch alarm.state {
        case .off, .sounding, .unreachable: "Alarm"
        case .leaving: "Arming"
        case .on: "Armed"
        case .noticed: "Someone’s inside"
        }
    }

    private var detail: String? {
        switch alarm.state {
        case .off, .leaving, .on: nil
        case .noticed, .sounding: alarm.room
        case .unreachable: "Offline"
        }
    }
}

/// Whether lights should go on and off while the alarm is on, as if someone were home.
private struct AlarmLightsButton: View {
    let lights: Alarm.Lights
    @Environment(HouseStore.self) private var store

    var body: some View {
        Button { store.set(lights, isOn: !lights.isOn) } label: {
            Image(systemName: lights.isOn ? "lightbulb.fill" : "lightbulb").frame(width: 20)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .tint(lights.isOn ? .glow : nil)
        .disabled(store.status != .live)
        .accessibilityLabel("Lights while armed")
        .accessibilityAddTraits(lights.isOn ? .isSelected : [])
    }
}
