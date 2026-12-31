import SwiftUI

/// The car from above, with its controls around it, next to the part they work on.
struct CarView: View {
    @Environment(HouseStore.self) private var store

    var body: some View {
        let car = store.house?.car
        ScrollView {
            if let car {
                VStack(spacing: 10) {
                    CarCharge(car: car)
                    CarFromAbove(car: car)
                    if car.has(.climate) { CarClimateBar(car: car) }
                    if car.has(.lock) { CarLockBar(car: car) }
                }
                // What it shows may be old without a connection.
                .disabled(store.status != .live)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
                .padding()
            } else {
                ContentUnavailableView("No car", systemImage: "car")
            }
        }
        .background { CarGlow(isWarm: car?.isClimateOn == true) }
        .navigationTitle(car?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let car, car.has(.lights) || car.has(.horn) {
                ToolbarItem(placement: .topBarTrailing) { CarMenu(car: car).disabled(store.status != .live) }
            }
        }
        .task(id: store.status) {
            if store.status == .live, let car = store.house?.car { await store.look(at: car) }
        }
        .refreshable { if let car = store.house?.car { await store.look(at: car) } }
    }
}

#Preview {
    NavigationStack { CarView() }
        .modifier(DemoPreview())
}
