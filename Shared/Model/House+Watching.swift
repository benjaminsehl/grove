/// The film or game on in the theatre, which comes on show like a group of speakers does.
extension House {
    /// The box that is on, or nil. An Apple TV without a film playing only counts while the receiver is on for it, because
    /// it stays awake long after everyone has left.
    var watching: MediaPlayer? {
        guard let theatre else { return nil }
        if let console = theatre.console, console.isOn, theatre.shows("Xbox") { return console }
        guard let streamer = theatre.streamer, streamer.isOn else { return nil }
        return streamer.state == .playing || theatre.shows("Apple TV") ? streamer : nil
    }

    /// Everything with a picture on: the theatre first, then the TVs.
    var pictures: [MediaPlayer] { [watching].compactMap { $0 } + screens.filter(\.isOn) }

    /// The film that was left paused in the theatre, once nobody is there.
    var pausedFilm: MediaPlayer? {
        guard let streamer = theatre?.streamer, streamer.state == .paused, streamer.title != nil, watching == nil else { return nil }
        return streamer
    }

    /// The screens that open apps for films.
    var filmScreens: [MediaPlayer] {
        [theatre?.streamer].compactMap { $0 }.filter { $0.system == .appleTV } + screens.filter { !ScreenApp.films(on: $0).isEmpty }
    }

    /// The console, and the TVs that play games from the cloud.
    var gameScreens: [MediaPlayer] {
        [theatre?.console].compactMap { $0 } + screens.filter { ScreenApp.xbox.address(on: $0.system) != nil }
    }

    /// One screen with a remote for each room. The theatre has the same room for its streamer and its console.
    func remoteScreens(besides screen: MediaPlayer? = nil) -> [MediaPlayer] {
        let inTheatre = [screen?.kind == .tv ? nil : screen, watching, theatre?.streamer, theatre?.console]
        return ([inTheatre.compactMap { $0 }.first { $0.remote != nil }].compactMap { $0 } + screens).filter { $0.remote != nil }
    }

    /// Whose remote to bring up: the picture on show, else any picture that is on, else the screen used last.
    func remoteScreen(shown: MediaPlayer.ID?, last: MediaPlayer.ID) -> MediaPlayer? {
        let on = pictures.filter { $0.remote != nil }
        let all = remoteScreens()
        return on.first { $0.id == shown } ?? on.first ?? all.first { $0.id == last } ?? all.first
    }

    /// What makes the sound of a picture.
    func sound(of player: MediaPlayer) -> MediaPlayer? {
        player.kind == .tv ? player : theatre?.receiver
    }
}

private extension Theatre {
    func shows(_ input: String) -> Bool {
        isOn && !receiver.hasMusic && receiver.source?.localizedCaseInsensitiveContains(input) == true
    }
}

extension MediaPlayer {
    /// Whether it plays on a screen rather than only aloud.
    var hasPicture: Bool { kind == .streamer || kind == .console || kind == .tv }

    /// The film or game, or else the app it is in. Netflix doesn't say what is on.
    var pictureTitle: String { title ?? source ?? name }
}
