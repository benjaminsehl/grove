import SwiftUI

/// The car and what is on it: each control is beside the part it works on, and the picture shows what is open or on.
struct CarFromAbove: View {
    let car: Car
    @Environment(HouseStore.self) private var store
    /// What moves by itself is asked about first, because nobody may be there to see it.
    @State private var question: CarChange?

    var body: some View {
        HStack(spacing: 0) {
            column {
                CarControl(car: car, control: .frunk, name: "Frunk", symbol: "car.side.front.open", isOn: isOpen(.frunk)) {
                    // It only closes by hand.
                    if !isOpen(.frunk) { question = .openFrunk }
                }
                CarControl(car: car, control: .windows, name: "Windows", symbol: "car.window.left", isOn: isOpen(.window)) {
                    store.set(.windows(isOpen: !isOpen(.window)), on: car)
                }
                CarControl(car: car, control: .charging, name: "Charging", symbol: "bolt.fill", isOn: isCharging, tint: .green) {
                    store.set(.charging(!isCharging), on: car)
                }
                .disabled(!car.canSwitchCharging)
            }
            Spacer(minLength: 0)
            CarPicture(car: car, isFlashing: store.isPending(.lights, on: car))
            Spacer(minLength: 0)
            column {
                CarControl(
                    car: car, control: .defrost, name: "Defrost", symbol: "windshield.front.and.heat.waves",
                    isOn: car.isDefrosting == true
                ) { store.set(.defrost(car.isDefrosting != true), on: car) }
                CarControl(car: car, control: .sentry, name: "Sentry Mode", symbol: "shield.fill", isOn: car.isOnGuard == true) {
                    store.set(.sentry(car.isOnGuard != true), on: car)
                }
                CarControl(car: car, control: .trunk, name: "Trunk", symbol: "car.side.rear.open", isOn: isOpen(.trunk)) {
                    question = .trunk(isOpen: !isOpen(.trunk))
                }
            }
        }
        .frame(height: CarPicture.height)
        .alert(question?.question ?? "", isPresented: isAsking, presenting: question) { change in
            Button(change == .trunk(isOpen: false) ? "Close" : "Open") { store.set(change, on: car) }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var isCharging: Bool { car.charging == .charging }

    private var isAsking: Binding<Bool> {
        Binding { question != nil } set: { if !$0 { question = nil } }
    }

    private func isOpen(_ part: Car.Part) -> Bool { car.openParts.contains(part) }

    private func column<Controls: View>(@ViewBuilder _ controls: () -> Controls) -> some View {
        VStack { controls() }
            .frame(width: CarControl.size)
            .padding(.vertical, 24)
    }
}

private extension CarChange {
    var question: String {
        switch self {
        case .openFrunk: "Open the frunk?"
        case .trunk(let isOpen): isOpen ? "Open the trunk?" : "Close the trunk?"
        default: ""
        }
    }
}
