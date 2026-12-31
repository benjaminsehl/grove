import Observation

/// What is still on its way to playing.
@MainActor
@Observable
final class MediaStart {
    /// The favorite that is bringing its rooms together.
    var favorite: Favorite.ID?
    /// A speaker that the latest music plays on, so its group comes on show.
    var speaker: MediaPlayer.ID?
    /// Music started from here since the app opened. Speakers only give its title back.
    var music: [Music] = []
    /// The theatre scene that is still turning things on.
    var scene: TheatreScene.Kind?
    /// The app or game that opens once the theatre is on.
    var pick: TheatrePick?
    /// The TV that was asked for last, until it is on.
    var tv: MediaPlayer.ID?
    /// The TV that is on its way back to its painting.
    var leaving: MediaPlayer.ID?
    /// What each TV was last asked to open. Not every TV says what it has on.
    var apps: [MediaPlayer.ID: ScreenApp] = [:]
    /// Whether music is on its way to the theatre's receiver.
    var isReceiverStarting = false
    @ObservationIgnored var theatreTask: Task<Void, Never>?
    @ObservationIgnored var projectorTask: Task<Void, Never>?
    @ObservationIgnored var tvTask: Task<Void, Never>?
}
