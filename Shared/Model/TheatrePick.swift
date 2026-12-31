/// What to open in the theatre: an app on the Apple TV, or a game.
enum TheatrePick: Equatable, Sendable {
    case app(String)
    case game(Game)
    /// The film that was left paused.
    case paused

    /// The scene that sets the theatre up for it.
    var scene: TheatreScene.Kind {
        switch self {
        case .app, .paused: .movie
        case .game: .xbox
        }
    }

    /// The box that opens it, or nil when the theatre has none.
    func player(in theatre: Theatre) -> MediaPlayer? {
        switch self {
        case .app, .paused: theatre.streamer
        case .game: theatre.console
        }
    }

    func command(on player: MediaPlayer) -> HouseCommand {
        switch self {
        case .app(let app): .open(app: app, on: player.id)
        case .game(let game): .launch(game, on: player.id)
        case .paused: .setMedia(player.id, .playing(true))
        }
    }
}
