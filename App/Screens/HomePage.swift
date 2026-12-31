import SwiftUI

/// The screens that open from another one, besides a single room.
enum HomePage: Hashable {
    case scenes, theatre, spotify, car
    /// A room, and which way to look first, measured from the back of the house.
    case room(Room.ID, heading: Float? = nil)
    case camera(Camera.ID)
    /// The naps of the child in a camera's room.
    case naps(Camera.ID)
    case fan(Fan.ID)
    case heater(Climate.ID)
    case schedule(Climate.ID)
    /// A room to look around in, by name, for the ones Home Assistant doesn't know.
    case look(String, heading: Float? = nil)

    @MainActor var screen: some View { page.clearOfTabBar() }

    @MainActor @ViewBuilder
    private var page: some View {
        switch self {
        case .scenes: ScenesView()
        case .theatre: TheatreView()
        case .spotify: SpotifyView()
        case .car: CarView()
        case .room(let id, let heading): RoomView(id: id, heading: heading)
        case .camera(let id): CameraView(id: id)
        case .naps(let id): NapsView(camera: id)
        case .fan(let id): FanView(id: id)
        case .heater(let id): HeaterView(id: id)
        case .schedule(let id): ScheduleView(id: id)
        case .look(let name, let heading): RoomPage(start: Passage(room: name, heading: heading))
        }
    }
}

extension House {
    /// What opens for a room in the house's picture. A room that only stands for some of another room's lights, such
    /// as the Landing, opens its own picture, and so does one without lights.
    func page(for room: Room?, named name: String, heading: Float? = nil) -> HomePage? {
        if let room, self.room(room.id)?.name == room.name { return .room(room.id, heading: heading) }
        return RoomPicture.folder(named: name) == nil ? room.map { .room($0.id) } : .look(name, heading: heading)
    }
}
