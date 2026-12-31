import Foundation

/// Which moment a room's picture shows, and what is on its screen.
struct Occasion: Equatable {
    let room: String
    let moment: RoomMoment.Kind
    let isPlaying: Bool
    let poster: URL?
}

/// A moment that is ready to be drawn.
struct Happening {
    let occasion: Occasion
    let picture: RoomMomentPicture
    let film: FilmScreen?
}
