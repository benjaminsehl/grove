extension HouseStore {
    /// Every theatre scene, as the family set it up.
    var theatreScenes: [TheatreScene] {
        house?.theatreScenes(saved: shelf.settings.scenes) ?? []
    }

    /// The scene the theatre is in or on its way to, going by the receiver's input.
    var currentTheatreScene: TheatreScene.Kind? {
        if let scene = starting.scene { return scene }
        guard let theatre = house?.theatre, theatre.isOn, let source = theatre.receiver.source else { return nil }
        return theatreScenes.first { $0.source == source }?.kind
    }

    func skipForward(_ player: MediaPlayer) {
        send(.next(player.id))
    }

    func skipBack(_ player: MediaPlayer) {
        send(.previous(player.id))
    }

    func seek(_ player: MediaPlayer, to second: Double) {
        send(.seek(player.id, to: second))
    }

    /// Turns on what a film needs and chooses the Apple TV's input. The house's own script also sets the lights. Without
    /// one they are left alone, and each device is asked on its own, so one that doesn't answer doesn't hold up the others.
    func start(_ theatre: Theatre) {
        starting.theatreTask?.cancel()
        starting.pick = nil
        if let script = house?.movieScript {
            starting.projectorTask?.cancel()
            send(.run(script.id))
            return
        }
        let source = theatreScenes.first { $0.kind == .movie }?.source
        for command in theatre.startCommands { send(command) }
        switchProjectorOnceSettled(in: theatre, isOn: true)
        starting.theatreTask = Task { if let source { await choose(source, on: theatre.receiver) } }
    }

    /// A projector that is warming up or cooling down is switched when its lamp is done, unless something else is asked before.
    private func switchProjectorOnceSettled(in theatre: Theatre, isOn: Bool) {
        starting.projectorTask?.cancel()
        guard let projector = theatre.projector, projector.change != nil else { return }
        starting.projectorTask = Task {
            let isSettled = await waitForHouse(patience: 36) { $0.projector?.change == nil }
            guard isSettled, !Task.isCancelled, house?.projector?.state == (isOn ? .off : .on) else { return }
            await perform(.setProjector(projector.id, isOn: isOn))
        }
    }

    /// A receiver that is still waking up ignores its input, so that comes once it is on.
    private func choose(_ source: String, on receiver: MediaPlayer) async {
        let isAwake = await waitForHouse { $0.theatre?.receiver.isOn == true }
        guard isAwake, !Task.isCancelled else { return }
        await perform(inOrder: [.setMedia(receiver.id, .source(source))])
    }

    /// Turns everything off, and brings back the lights that a scene changed.
    func stop(_ theatre: Theatre) {
        starting.theatreTask?.cancel()
        let bringsLightsBack = currentTheatreScene?.bringsLightsBack == true
        let isStartingFilm = starting.scene == .movie || house?.movieScript?.isRunning == true
        let script = isStartingFilm ? house?.movieScript : nil
        starting.scene = nil
        starting.pick = nil
        if let script {
            Task {
                // Otherwise it goes on turning things on.
                await perform(inOrder: [.stopScript(script.id)])
                for command in theatre.stopCommands { send(command) }
            }
        } else {
            for command in theatre.stopCommands { send(command) }
        }
        switchProjectorOnceSettled(in: theatre, isOn: false)
        if bringsLightsBack { Task { await perform(inOrder: [.restoreLights, .forgetLights]) } }
    }

    /// Sets the lights and starts what the scene needs. Another scene takes over from one that is still starting.
    func start(_ scene: TheatreScene, in theatre: Theatre, opening pick: TheatrePick? = nil) {
        starting.theatreTask?.cancel()
        let wasOn = theatre.isOn
        // Going from one film or game to the next leaves the lights as somebody may have set them since.
        let keepsLights = pick != nil && wasOn && starting.scene == nil && currentTheatreScene == scene.kind
        starting.scene = scene.kind
        starting.pick = pick
        if scene.kind == .movie, !keepsLights, let script = house?.movieScript {
            starting.projectorTask?.cancel()
            starting.theatreTask = Task { await run(script, for: scene, in: theatre, opening: pick) }
            return
        }
        switchProjectorOnceSettled(in: theatre, isOn: scene.usesProjector)
        starting.theatreTask = Task {
            if !wasOn, scene.kind.bringsLightsBack, !scene.lights.isEmpty {
                await perform(inOrder: [.rememberLights(Array(scene.lights.keys).sorted())])
            }
            guard !Task.isCancelled else { return }
            let lights = keepsLights ? [] : house?.lightCommands(for: scene) ?? []
            let commands = lights + theatre.commands(leavingOnlyWhatIsFor: scene) + theatre.startCommands(
                withStreamer: scene.usesStreamer, console: scene.usesConsole,
                projector: scene.usesProjector
            )
            for command in commands { send(command) }
            if let source = scene.source { await choose(source, on: theatre.receiver) }
            if let pick, !Task.isCancelled { await open(pick) }
            guard !Task.isCancelled else { return }
            starting.scene = nil
            starting.pick = nil
        }
    }

    /// Leaves the start to the house, which may first have to wait for a projector that is cooling down.
    private func run(_ script: MovieScript, for scene: TheatreScene, in theatre: Theatre, opening pick: TheatrePick?) async {
        for command in theatre.commands(leavingOnlyWhatIsFor: scene) { send(command) }
        await perform(inOrder: [.run(script.id)])
        let isAwake = await waitForHouse(patience: 16) { $0.theatre?.receiver.isOn == true }
        if isAwake, let pick, !Task.isCancelled { await open(pick) }
        guard !Task.isCancelled else { return }
        starting.scene = nil
        starting.pick = nil
    }

    /// Sets the theatre up for an app or a game, and opens it: one tap for all of it.
    func start(_ pick: TheatrePick, in theatre: Theatre) {
        guard var scene = theatreScenes.first(where: { $0.kind == pick.scene }) else { return }
        // An app needs the Apple TV, even when the family left it out of the scene.
        if pick.scene == .movie { scene.usesStreamer = true }
        start(scene, in: theatre, opening: pick)
    }

    /// An Xbox takes up to half a minute to wake, and Home Assistant only asks how it is every ten seconds.
    private func open(_ pick: TheatrePick) async {
        guard let player = house?.theatre.flatMap(pick.player) else { return }
        let isAwake = await waitForHouse(patience: 12) { house in
            house.players.contains { $0.id == player.id && $0.isOn }
        }
        guard !Task.isCancelled else { return }
        guard isAwake else {
            notice = "\(player.name) didn’t wake up"
            return
        }
        if pick == .paused { await waitForPicture() }
        await perform(inOrder: [pick.command(on: player)])
    }

    /// A film goes on once the projector shows it, or soon after that when it doesn't answer.
    private func waitForPicture() async {
        _ = await waitForHouse(patience: 10) { house in
            guard let projector = house.projector, projector.state != .unreachable else { return true }
            return projector.state == .on && projector.change == nil
        }
    }

    /// Brings a favorite's rooms together and plays it there.
    func play(_ favorite: Favorite) {
        let commands = house?.commands(toPlay: favorite) ?? []
        let receiver = house?.receiver(for: favorite)
        guard !commands.isEmpty || receiver != nil else {
            notice = "None of the speakers for \(favorite.name) answer"
            return
        }
        starting.favorite = favorite.id
        starting.speaker = house?.speakers(for: favorite).first?.id ?? receiver?.id
        starting.music.append(favorite.music)
        Task {
            await perform(inOrder: commands)
            if let receiver, let volume = favorite.volumes[receiver.id] {
                await play(favorite.music, onReceiver: receiver, volume: volume, isShuffled: favorite.isShuffled)
            }
            if starting.favorite == favorite.id { starting.favorite = nil }
        }
    }

    /// Wakes the receiver and sets how loud it is before the music, so nothing starts loud.
    func play(
        _ music: Music, onReceiver receiver: MediaPlayer, volume: Double, isShuffled: Bool, from start: MusicStart? = nil
    ) async {
        starting.isReceiverStarting = true
        defer { starting.isReceiverStarting = false }
        if !receiver.isOn { send(.setMedia(receiver.id, .power(true))) }
        guard await waitForHouse(until: { $0.theatre?.receiver.isOn == true }) else { return }
        await perform(inOrder: [.setMedia(receiver.id, .volume(volume))])
        guard let receiverMusic else {
            await perform(.play(music, on: receiver.id))
            return
        }
        do {
            try await receiverMusic.play(music, from: start, isShuffled: isShuffled, on: receiver)
        } catch {
            notice = error.localizedDescription
        }
    }
}
