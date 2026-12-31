import SwiftUI

/// Warming or cooling the cabin before a drive.
struct CarClimateBar: View {
    let car: Car
    @Environment(HouseStore.self) private var store

    var body: some View {
        let isOn = car.isClimateOn == true
        let isPending = store.isPending(.climate, on: car)
        HStack(spacing: 12) {
            Button { store.set(.climate(!isOn), on: car) } label: {
                Image(systemName: "fan.fill")
                    .font(.title3)
                    .symbolEffect(.pulse, isActive: isPending)
                    .foregroundStyle(isOn ? .black : .primary)
                    .frame(width: 56, height: 56)
                    .background(isOn ? Color.glow : .button, in: .circle)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .disabled(isPending)
            .sensoryFeedback(.selection, trigger: isOn)
            .accessibilityLabel("Climate")
            .accessibilityValue(car.cabin)
            .accessibilityAddTraits(isOn ? .isSelected : [])
            // A cabin cools down while the car sleeps, and nobody measures it then.
            if let inside = car.inside, car.asleepSince == nil {
                Text("\(inside.degrees) inside").foregroundStyle(.secondary).accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            if let target = car.target {
                TemperatureStepper(name: "Cabin", value: target, range: Car.temperatures, step: 0.5) {
                    store.set(.temperature($0), on: car)
                }
            }
        }
        .padding(.leading, 4)
        .padding(.trailing, 10)
        .frame(height: SlideButton.height)
        .modifier(CardBackground(shape: .capsule))
    }
}
