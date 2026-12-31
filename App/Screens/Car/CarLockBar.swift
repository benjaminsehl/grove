import SwiftUI

/// Locking takes a tap, and unlocking a slide, as for the doors of the house.
struct CarLockBar: View {
    let car: Car
    @Environment(HouseStore.self) private var store

    var body: some View {
        let isMoving = store.isPending(.lock, on: car)
        VStack(spacing: 10) {
            if isMoving {
                Text(car.isLocked == true ? "Locking" : "Unlocking")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: SlideButton.height)
                    .modifier(CardBackground(shape: .capsule))
            } else {
                if car.isLocked != false {
                    SlideButton(title: "Unlock", action: "Unlock the car") { store.set(.locked(false), on: car) }
                }
                if car.isLocked != true { lock }
            }
        }
        .font(.body.weight(.semibold))
        .sensoryFeedback(.success, trigger: isMoving) { wasMoving, isMoving in wasMoving && !isMoving }
    }

    private var lock: some View {
        Button { store.set(.locked(true), on: car) } label: {
            Label("Lock", systemImage: "lock.fill")
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity, minHeight: SlideButton.height)
                .background(.glow, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}
