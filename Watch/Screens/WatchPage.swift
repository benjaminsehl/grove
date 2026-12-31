import SwiftUI

/// Everything that opens from the house.
enum WatchPage: Hashable {
    case scenes, cameras, climate, media
    /// The doors, the appliances and the car.
    case around
    case rooms(Floor.ID)
    case room(Room.ID)
    /// Everything in a room, one by one.
    case devices(Room.ID)
    case light(Light.ID)
    case fan(Fan.ID)
    case heaters
    case heater(Climate.ID)
    case speakers
    case speaker(MediaPlayer.ID)
    case play

    @ViewBuilder
    var screen: some View {
        switch self {
        case .scenes: ScenesPage()
        case .cameras: CamerasPage()
        case .climate: ClimatePage()
        case .media: MusicPage()
        case .around: AroundPage()
        case .rooms(let id): RoomsPage(floor: id)
        case .room(let id): RoomPage(id: id)
        case .devices(let id): DevicesPage(room: id)
        case .light(let id): LightPage(id: id)
        case .fan(let id): FanPage(id: id)
        case .heaters: HeatersPage()
        case .heater(let id): HeaterPage(id: id)
        case .speakers: SpeakersPage()
        case .speaker(let id): SpeakerPage(id: id)
        case .play: PlayPage()
        }
    }
}
