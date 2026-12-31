import SwiftUI

/// How full it is and how far that goes, over the battery that also sets where charging stops.
struct CarCharge: View {
    let car: Car
    @Environment(HouseStore.self) private var store
    /// Where the finger has the limit.
    @State private var draft: Double?

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .lastTextBaseline) {
                Text(car.battery.map(car.percent) ?? "–")
                    .font(.system(size: 60, weight: .bold))
                    .tracking(-2)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Spacer(minLength: 8)
                facts
            }
            .accessibilityElement(children: .combine)
            if let battery = car.battery {
                CarBattery(car: car, level: battery, draft: $draft) { store.set(.limit($0), on: car) }
            }
        }
    }

    /// The limit takes the place of the range while a finger moves it.
    private var facts: some View {
        TimelineView(.everyMinute) { context in
            VStack(alignment: .trailing, spacing: 2) {
                if let draft {
                    Text(car.percent(draft)).monospacedDigit()
                } else if let range = car.range {
                    Text("\(Int(range.rounded())) km")
                }
                if let note = car.note(at: context.date, isWaking: isWaking) {
                    Text(note).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .font(.body.weight(.semibold))
        }
    }

    private var isWaking: Bool {
        car.asleepSince != nil && Car.Control.allCases.contains { store.isPending($0, on: car) }
    }
}
