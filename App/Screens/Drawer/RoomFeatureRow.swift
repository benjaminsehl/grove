import SwiftUI

/// One thing in a room, with its control.
struct RoomFeatureRow: View {
    let feature: RoomFeature
    @Environment(HouseStore.self) private var store

    var body: some View {
        switch feature {
        case .lights(let lights): Pairs(items: lights) { LightTile(light: $0) }
        case .scenes(let scenes): SceneGrid(scenes: scenes)
        case .theatre(let theatre): TheatreBar(theatre: theatre)
        case .screen(let screen):
            ControlBar(symbol: "tv.fill", name: screen.name, detail: screen.status(isSwitching: store.isSwitching(screen.id))) {
                PlayerPower(player: screen)
            }
        case .song(let speaker): SongBar(speaker: speaker)
        case .speaker(let speaker): SpeakerCard(speaker: speaker)
        case .fan(let fan): FanBar(fan: fan)
        case .heater(let heater): HeaterBar(heater: heater, name: heater.kind.name)
        case .thermostat(let thermostat): ThermostatCard(climate: thermostat)
        case .camera(let camera): CameraTile(camera: camera)
        }
    }
}
