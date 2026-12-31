/// Watching and playing on any screen, thought of by room rather than by device.
extension HouseStore {
    /// The screen that was asked for and is still on its way.
    var startingScreen: MediaPlayer? {
        guard let house else { return nil }
        if let tv = starting.tv { return house.players.first { $0.id == tv } }
        return switch starting.scene {
        case .movie: house.theatre?.streamer
        case .xbox: house.theatre?.console
        case nil where house.movieScript?.isRunning == true: house.theatre?.streamer
        case .music, nil: nil
        }
    }

    /// Whether a screen is on its way, or its projector still warms up.
    func isStarting(_ player: MediaPlayer) -> Bool {
        startingScreen?.id == player.id || player.kind != .tv && house?.projector?.change == .warming
    }

    /// The app a screen is in. A TV that doesn't say so is taken to be in the one it was last asked for.
    func app(on player: MediaPlayer) -> ScreenApp? {
        player.source.flatMap(ScreenApp.init(running:)) ?? starting.apps[player.id]
    }

    /// Opens an app, and first turns on what it takes to see it.
    func open(_ app: ScreenApp, on player: MediaPlayer) {
        if player.kind != .tv, let theatre = house?.theatre {
            starting.tv = nil
            start(.app(app.name(on: player)), in: theatre)
        } else if let address = app.address(on: player.system) {
            starting.tvTask?.cancel()
            starting.apps[player.id] = app
            starting.tv = player.id
            starting.tvTask = Task {
                if !player.isOn { await wake(player) }
                guard !Task.isCancelled else { return }
                await perform(.openApp(at: address, on: player.id, through: player.starter))
                if player.appSensor != nil, !Task.isCancelled { await waitToSee(app, on: player) }
                if !Task.isCancelled { starting.tv = nil }
            }
        }
    }

    /// A TV takes the request either way, so only what it has open afterwards tells whether it worked.
    private func waitToSee(_ app: ScreenApp, on tv: MediaPlayer) async {
        let isOpen = await waitForHouse { house in
            house.players.contains { $0.id == tv.id && $0.source.flatMap(ScreenApp.init(running:)) == app }
        }
        if !isOpen, !Task.isCancelled { notice = "\(app.name) didn’t open" }
    }

    /// A TV that has just come on needs a moment before it opens anything. One that doesn't say it is on gets asked anyway.
    private func wake(_ tv: MediaPlayer) async {
        if !isShowingArt(tv) {
            set(.power(true), on: tv)
            let isAwake = await waitForHouse { house in
                house.players.contains { $0.id == tv.id && ($0.isOn || $0.isShowingArt) }
            }
            // Its art switch can be a few seconds behind.
            if isAwake { try? await Task.sleep(for: responseTimeout * (tv.artSwitch == nil ? 0.5 : 1.2)) }
        }
        guard !Task.isCancelled, let art = tv.artSwitch, isShowingArt(tv) else { return }
        send(.leaveArt(tv.id, through: art))
        let isWatchable = await waitForHouse { house in house.players.contains { $0.id == tv.id && $0.isOn } }
        if isWatchable { try? await Task.sleep(for: responseTimeout / 2) }
    }

    private func isShowingArt(_ tv: MediaPlayer) -> Bool {
        confirmed?.players.contains { $0.id == tv.id && $0.isShowingArt } == true
    }

    /// Turns a TV on to its apps rather than to a painting. One that was really off may first come back with its painting.
    func turnOn(_ tv: MediaPlayer) {
        if let art = tv.artSwitch, isShowingArt(tv) { return send(.leaveArt(tv.id, through: art)) }
        starting.tvTask?.cancel()
        starting.tv = tv.id
        starting.tvTask = Task {
            if tv.artSwitch == nil { await wake(tv) } else { await start(tv) }
            if !Task.isCancelled { starting.tv = nil }
        }
    }

    /// Either its apps or its painting tells that it came on. Home Assistant can take most of a minute to notice that a TV
    /// went off, and doesn't turn it on until then, so this asks twice.
    private func start(_ tv: MediaPlayer) async {
        let command = tv.starter.map { HouseCommand.start(tv.id, through: $0) } ?? .setMedia(tv.id, .power(true))
        for _ in 0..<2 {
            Task { await perform(command, quietly: true) }
            let isAwake = await waitForHouse(patience: 5) { house in
                house.players.contains { $0.id == tv.id && ($0.isOn || $0.isShowingArt) }
            }
            if isAwake || Task.isCancelled { return }
        }
        notice = "\(tv.name) didn’t turn on"
    }

    /// The power button of a remote: what is on goes off, and the other way around.
    func togglePower(_ player: MediaPlayer) {
        guard starting.leaving != player.id else { return }
        if player.kind == .tv {
            if player.isOn { turnOff(player) } else { turnOn(player) }
        } else if let theatre = house?.theatre {
            if theatre.isOn || player.isOn {
                stop(theatre)
            } else if let scene = theatreScenes.first(where: { $0.kind == (player.kind == .console ? .xbox : .movie) }) {
                start(scene, in: theatre)
            }
        }
    }

    /// Turns off everything that a picture needs, and nothing else. A TV that can show a painting goes back to that.
    func turnOff(_ player: MediaPlayer) {
        if player.kind != .tv, let theatre = house?.theatre {
            stop(theatre)
        } else {
            if starting.tv == player.id {
                starting.tvTask?.cancel()
                starting.tv = nil
            }
            starting.apps[player.id] = nil
            if let art = player.artSwitch {
                guard starting.leaving != player.id else { return }
                starting.leaving = player.id
                Task {
                    await bringBack(art, on: player)
                    starting.leaving = nil
                }
            } else {
                set(.power(false), on: player)
            }
        }
    }

    /// Asked to turn off, a Frame TV closes its app and shows its painting. But if it already shows that, it really turns
    /// off. So it is only asked while the house itself, whatever a screen still shows, says that an app is open.
    private func bringBack(_ art: String, on tv: MediaPlayer) async {
        let isInApp = confirmed?.players.contains { $0.id == tv.id && $0.isInApp } == true
        guard isInApp else { return await perform(.showArt(tv.id, through: art)) }
        // It can do so and still answer with an error, so only the app counts. Until its sensor stops naming that, which
        // takes longer than its other entry needs to say off, asking again would really turn it off.
        Task { await perform(.setMedia(tv.id, .power(false)), quietly: true) }
        let isClosed = await waitForHouse(patience: 6) { house in
            house.players.contains { $0.id == tv.id && !$0.isInApp && ($0.source == nil || $0.isShowingArt) }
        }
        if !isClosed { notice = "\(tv.name) didn’t turn off" }
    }

    /// Whether there is a remote. It works whatever a screen says about itself, because TVs can be wrong about being on.
    func takesButtons(_ player: MediaPlayer) -> Bool { player.remote != nil }

    func press(_ button: RemoteButton, on player: MediaPlayer) {
        guard let remote = player.remote, let system = player.system else { return }
        if button == .home { starting.apps[player.id] = nil }
        send(.press(button, on: remote, system))
    }

    func togglePlaying(_ player: MediaPlayer) {
        switch player.state {
        case .playing: set(.playing(false), on: player)
        case .paused: set(.playing(true), on: player)
        case .off, .idle, .unreachable: send(.togglePlaying(player.id))
        }
    }

    /// One step louder or softer for what is on show: a picture, or the rooms that play music.
    func stepVolume(onShow player: MediaPlayer, isLouder: Bool) {
        if player.hasPicture {
            stepVolume(of: player, isLouder: isLouder)
        } else if let volume = player.volume {
            setVolume(ofGroup: player, to: min(max(volume + (isLouder ? 0.02 : -0.02), 0), 1))
        }
    }

    /// One step louder or softer, wherever the sound of a picture comes from.
    func stepVolume(of player: MediaPlayer, isLouder: Bool) {
        guard let sound = house?.sound(of: player), sound.isOn || takesButtons(sound) else { return }
        if sound.canSetVolume, let volume = sound.volume {
            set(.volume(min(max(volume + (isLouder ? 0.02 : -0.02), 0), 1)), on: sound)
        } else {
            send(.stepVolume(sound.id, isLouder: isLouder))
        }
    }
}
