import SwiftUI

/// Finding the car in a parking lot.
struct CarMenu: View {
    let car: Car
    @Environment(HouseStore.self) private var store

    var body: some View {
        Menu("More", systemImage: "ellipsis") {
            if car.has(.lights) { Button("Flash", systemImage: "headlight.high.beam") { store.set(.flash, on: car) } }
            if car.has(.horn) { Button("Honk", systemImage: "horn") { store.set(.honk, on: car) } }
        }
    }
}
