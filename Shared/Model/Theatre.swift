/// The devices it takes to watch a film or play a game, started and stopped together. Its lights are left alone.
struct Theatre: Equatable, Sendable {
    let receiver: MediaPlayer
    /// The Apple TV.
    let streamer: MediaPlayer?
    /// The Xbox. It takes long to answer, so nothing else waits for it.
    let console: MediaPlayer?
    /// Nil until Home Assistant knows the projector.
    let projector: Projector?

    /// The Apple TV can look awake when nobody is watching, so it only counts when the receiver doesn't answer.
    var isOn: Bool {
        if receiver.state != .unreachable { return receiver.isOn }
        return projector?.state == .on || streamer?.isOn == true
    }

    /// Whether the receiver is on without a picture, as when it plays music.
    var isWithoutPicture: Bool { isOn && projector?.state == .off }

    /// The devices that answer, in plain words. Empty when none do.
    var reachableNames: [String] {
        let devices: [(name: String, answers: Bool?)] = [
            ("Projector", projector.map { $0.state != .unreachable }),
            ("Receiver", receiver.state != .unreachable),
            ("Apple TV", streamer.map { $0.state != .unreachable }),
        ]
        return devices.filter { $0.answers == true }.map(\.name)
    }

    var deviceIDs: [String] {
        [receiver.id, streamer?.id, projector?.id].compactMap { $0 }
    }

    /// Turns on everything that isn't on yet.
    var startCommands: [HouseCommand] { startCommands(withStreamer: true, console: false, projector: true) }

    /// An idle Apple TV may be asleep, so it is woken as well.
    func startCommands(
        withStreamer usesStreamer: Bool, console usesConsole: Bool, projector usesProjector: Bool
    ) -> [HouseCommand] {
        let asleep = players.filter {
            ($0.kind != .streamer || usesStreamer) && $0.canTurnOn && ($0.state == .off || $0.state == .idle)
        } + [console].compactMap { $0 }.filter { usesConsole && $0.state == .off }
        return (usesProjector ? projectorCommands(from: .off, isOn: true) : []) + asleep.map { .setMedia($0.id, .power(true)) }
    }

    /// Turns off what a scene has no use for, as when music follows a film. The receiver always stays on.
    func commands(leavingOnlyWhatIsFor scene: TheatreScene) -> [HouseCommand] {
        let idle = [scene.usesStreamer ? nil : streamer, scene.usesConsole ? nil : console].compactMap { $0 }
        return (scene.usesProjector ? [] : projectorCommands(from: .on, isOn: false))
            + idle.filter(\.isOn).map { .setMedia($0.id, .power(false)) }
    }

    var stopCommands: [HouseCommand] {
        projectorCommands(from: .on, isOn: false) + (players + [console].compactMap { $0 }).filter(\.isOn).map { .setMedia($0.id, .power(false)) }
    }

    private var players: [MediaPlayer] { [receiver] + (streamer.map { [$0] } ?? []) }

    /// Leaves out a projector that is still warming up or cooling down, which has to finish first.
    private func projectorCommands(from state: Projector.State, isOn: Bool) -> [HouseCommand] {
        guard let projector, projector.state == state, projector.change == nil else { return [] }
        return [.setProjector(projector.id, isOn: isOn)]
    }
}

extension House {
    /// Nil in a house without a receiver.
    var theatre: Theatre? {
        guard let receiver = players.first(where: { $0.kind == .receiver }) else { return nil }
        return Theatre(
            receiver: receiver, streamer: players.first { $0.kind == .streamer },
            console: players.first { $0.kind == .console }, projector: projector
        )
    }
}
