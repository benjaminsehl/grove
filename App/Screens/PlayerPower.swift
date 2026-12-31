import SwiftUI

/// Turns a TV, receiver or Apple TV on and off.
struct PlayerPower: View {
    let player: MediaPlayer
    @Environment(HouseStore.self) private var store

    var body: some View {
        Toggle(player.name, isOn: Binding { player.isOn } set: { set($0) })
            .labelsHidden()
            .disabled(player.state == .unreachable || (!player.isOn && !player.canTurnOn))
            .sensoryFeedback(.selection, trigger: player.isOn)
    }

    private func set(_ isOn: Bool) {
        switch (player.kind, isOn) {
        case (.tv, true): store.turnOn(player)
        case (.tv, false): store.turnOff(player)
        default: store.set(.power(isOn), on: player)
        }
    }
}
