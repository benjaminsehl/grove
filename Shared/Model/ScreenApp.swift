/// An app on a screen, and how to open it on each kind.
enum ScreenApp: String, CaseIterable, Identifiable, Sendable {
    case netflix, primeVideo, appleTV, youTube, disney, crave, plex, infuse
    /// Games from the cloud, without a console.
    case xbox

    var id: Self { self }

    var name: String {
        switch self {
        case .netflix: "Netflix"
        case .primeVideo: "Prime Video"
        case .appleTV: "Apple TV"
        case .youTube: "YouTube"
        case .disney: "Disney+"
        case .crave: "Crave"
        case .plex: "Plex"
        case .infuse: "Infuse"
        case .xbox: "Xbox"
        }
    }

    /// The apps for films to offer on a screen. Only an Apple TV that is awake says which ones it has. Any other screen
    /// gets those that nearly every one has.
    static func films(on player: MediaPlayer) -> [ScreenApp] {
        switch player.system {
        case .appleTV where !player.sources.isEmpty: films.filter { $0.source(on: player) != nil }
        case .appleTV: [.netflix, .primeVideo, .appleTV, .youTube, .disney]
        case .samsung, .android: films.filter { $0.address(on: player.system) != nil }
        case .xbox, nil: []
        }
    }

    private static let films = allCases.filter { $0 != .xbox }

    /// The app that a screen says it is in, by its name or, on a Google TV, by its package.
    init?(running source: String) {
        let match = Self.allCases.first { app in
            app.names.contains { $0.caseInsensitiveCompare(source) == .orderedSame } || app.package == source
        }
        guard let match else { return nil }
        self = match
    }

    /// What to ask an Apple TV for. One that is asleep doesn't say what it calls the app.
    func name(on player: MediaPlayer) -> String { source(on: player) ?? names[0] }

    /// What an Apple TV calls it, when it is installed there.
    private func source(on player: MediaPlayer) -> String? {
        player.sources.first { source in names.contains { $0.caseInsensitiveCompare(source) == .orderedSame } }
    }

    /// What opens it on a TV. Samsung numbers its apps. Google TV opens links more reliably than packages.
    func address(on system: MediaPlayer.System?) -> String? {
        switch system {
        case .samsung: samsungNumber
        case .android: link
        case .appleTV, .xbox, nil: nil
        }
    }

    /// The Apple TV's own app is just called TV there.
    private var names: [String] { self == .appleTV ? ["TV", name] : [name] }

    private var samsungNumber: String? {
        switch self {
        case .netflix: "3201907018807"
        case .primeVideo: "3201910019365"
        case .appleTV: "3201807016597"
        case .youTube: "111299001912"
        case .disney: "3201901017640"
        case .xbox: "3202203026799"
        case .crave, .plex, .infuse: nil
        }
    }

    private var link: String? {
        switch self {
        case .netflix: "netflix://"
        case .primeVideo: "https://app.primevideo.com"
        case .appleTV: "https://tv.apple.com"
        case .youTube: "https://www.youtube.com"
        case .disney: "https://www.disneyplus.com"
        case .crave, .plex, .infuse, .xbox: nil
        }
    }

    private var package: String? {
        switch self {
        case .netflix: "com.netflix.ninja"
        case .primeVideo: "com.amazon.amazonvideo.livingroom"
        case .appleTV: "com.apple.atve.sony.appletv"
        case .youTube: "com.google.android.youtube.tv"
        case .disney: "com.disney.disneyplus"
        case .plex: "com.plexapp.android"
        case .crave, .infuse, .xbox: nil
        }
    }
}
