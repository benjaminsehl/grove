import SwiftUI

/// The car's charge, and whether it is locked.
struct CarCard: View {
    let car: Car

    var body: some View {
        TimelineView(.everyMinute) { context in
            DeviceStatus(
                name: car.name,
                status: [car.charge(at: context.date), car.condition(at: context.date)].compactMap(\.self).joined(separator: "\n"),
                symbol: car.symbol,
                needsYou: car.trouble != nil
            )
        }
    }
}

#Preview {
    if let car = House.demo.car { CarCard(car: car).padding() }
}
