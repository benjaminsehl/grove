import SwiftUI

/// A fan's speed, set with the Crown.
struct FanPage: View {
    let id: Fan.ID
    @Environment(HouseStore.self) private var store

    var body: some View {
        if let fan = store.house?.fans.first(where: { $0.id == id }) {
            CrownValue(level: fan.isOn ? fan.speed ?? 0 : 0, step: fan.speedStep ?? 0.1, onChange: { store.setSpeed(of: fan, to: $0) }) {
                BigValue(text: $0 > 0 ? $0.percent : fan.speedText, name: fan.name, detail: fan.air)
            }
            .corners {
                CornerButton(name: fan.name, symbol: "power", isOn: fan.isOn) { store.set(.power(!fan.isOn), on: fan) }
                Spacer()
            }
        }
    }
}
