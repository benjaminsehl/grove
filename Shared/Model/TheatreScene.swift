/// One way to use the theatre: what turns on, which input the receiver takes, and how the lights are.
struct TheatreScene: Identifiable, Codable, Equatable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable {
        case movie, xbox, music
    }

    let kind: Kind
    /// The receiver's input. Nil leaves it as it is.
    var source: String?
    var usesStreamer: Bool
    var usesProjector: Bool
    /// How bright each light gets, from 0 for off to 1. Lights that aren't here are left alone.
    var lights: [Light.ID: Double]

    var id: Kind { kind }
    var usesConsole: Bool { kind == .xbox }
}

extension TheatreScene.Kind {
    var name: String {
        switch self {
        case .movie: "Movie"
        case .xbox: "Xbox"
        case .music: "Music"
        }
    }

    /// What the receiver calls the input, or part of it.
    fileprivate var usualSource: String {
        switch self {
        case .movie: "Apple TV"
        case .xbox: "Xbox"
        case .music: "Music"
        }
    }

    fileprivate var sconces: Double {
        switch self {
        case .movie: 0.1
        case .xbox: 0.3
        case .music: 0.5
        }
    }

    /// Home Assistant already brings the lights back after a film, when the receiver turns off. The app does it for the rest.
    var bringsLightsBack: Bool { self != .movie }
}

extension House {
    var theatreRoom: Room? {
        guard let theatre else { return nil }
        return (theatre.streamer?.room ?? theatre.receiver.room).flatMap(room)
    }

    /// Every theatre scene, as it was saved or else as a good guess.
    func theatreScenes(saved: [TheatreScene]) -> [TheatreScene] {
        guard let theatre else { return [] }
        return TheatreScene.Kind.allCases.map { kind in
            saved.first { $0.kind == kind } ?? suggestedScene(kind, in: theatre)
        }
    }

    private func suggestedScene(_ kind: TheatreScene.Kind, in theatre: Theatre) -> TheatreScene {
        TheatreScene(
            kind: kind,
            source: theatre.receiver.sources.first { $0.localizedCaseInsensitiveContains(kind.usualSource) },
            usesStreamer: kind == .movie,
            usesProjector: kind != .music,
            lights: Dictionary(uniqueKeysWithValues: (theatreRoom?.lights ?? []).map {
                ($0.id, $0.name.localizedCaseInsensitiveContains("sconce") ? kind.sconces : 0)
            })
        )
    }

    /// Changes only the lights that answer, and only those still in the theatre.
    func lightCommands(for scene: TheatreScene) -> [HouseCommand] {
        let lights = (theatreRoom?.reachableLights ?? []).compactMap { light in
            scene.lights[light.id].map { (light: light, level: $0) }
        }
        let dark = lights.filter { $0.level < 0.01 }.map(\.light.id)
        return (dark.isEmpty ? [] : [.turnOff(dark)]) + lights.filter { $0.level >= 0.01 }.map {
            $0.light.isDimmable ? .dim([$0.light.id], to: $0.level) : .turnOn([$0.light.id])
        }
    }
}
