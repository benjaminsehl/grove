import Foundation

extension MediaPlayer {
    /// Home Assistant often lists one device through several integrations. These are the ones that repeat a
    /// device the app already shows: a second entry for the Frame TV, the Denon's HEOS side, and Chromecasts.
    private static let repeats: Set<String> = [starterPlatform, "heos", "cast"]
    /// The Frame TV's second entry always says "off", but only it can turn the TV on.
    private static let starterPlatform = "samsungtv_smart"
    /// What Home Assistant calls a speaker's own inputs.
    private static let inputs: Set<String> = ["Line-in", "TV"]
    private static let turnOnFeature = 128
    private static let setVolumeFeature = 4

    init?(_ entity: Registry.Entity, named name: String, state: EntityState?) {
        guard entity.domain == "media_player", let platform = entity.platform,
              !Self.repeats.contains(platform) else { return nil }
        let kind: Kind? = switch (platform, state?.attributes["device_class"]?.string) {
        case ("sonos", _): .speaker
        case ("apple_tv", _): .streamer
        case ("xbox", _): .console
        case (_, "tv"): .tv
        case (_, "receiver"): .receiver
        default: nil
        }
        guard let kind else { return nil }
        self.init(id: entity.entity_id, name: name.replacing(/\ Speakers?$/, with: ""), kind: kind)
        system = switch platform {
        case "apple_tv": .appleTV
        case "xbox": .xbox
        case "samsungtv": .samsung
        case "androidtv_remote": .android
        default: nil
        }
    }

    /// Whether this entry is only good for turning on the TV of the same name.
    static func isStarter(_ entity: Registry.Entity) -> Bool {
        entity.domain == "media_player" && entity.platform == starterPlatform
    }

    /// The switch is named after the TV, or after its second entry.
    static func artSwitch(of tv: String, startedBy starter: String?, among known: Set<String>) -> String? {
        helper("switch", "art_mode", of: tv, startedBy: starter, among: known)
    }

    /// The sensor is named in the same way.
    static func appSensor(of tv: String, startedBy starter: String?, among known: Set<String>) -> String? {
        helper("sensor", "app", of: tv, startedBy: starter, among: known)
    }

    private static func helper(_ domain: String, _ ending: String, of tv: String, startedBy starter: String?, among known: Set<String>) -> String? {
        [tv, starter].compactMap { $0 }
            .map { "\(domain).\($0.dropFirst("media_player.".count))_\(ending)" }
            .first(where: known.contains)
    }

    /// - Parameter art: What the TV's own art switch says. The TV calls itself on either way, and a painting isn't watching.
    /// - Parameter sensor: What knows the app that is open. The art switch stays on over an app, as does all else the TV says.
    func reading(_ entity: EntityState, showingArt art: EntityState? = nil, app sensor: EntityState? = nil) -> MediaPlayer {
        var player = self
        player.state = switch entity.state {
        case "unavailable", "unknown": .unreachable
        case "off", "standby": .off
        case "playing", "buffering": .playing
        case "paused": .paused
        default: .idle
        }
        player.volume = entity.attributes["volume_level"]?.number
        // The sound of a computer or a TV isn't music. Home Assistant names it like a song, one that is paused while it is quiet.
        let isInput = kind == .speaker && entity.attributes["source"]?.string.map(Self.inputs.contains) == true
        if isInput, player.state == .playing || player.state == .paused { player.state = .idle }
        player.title = entity.attributes["media_title"]?.string
        player.artist = entity.attributes["media_artist"]?.string
        player.playlist = entity.attributes["media_playlist"]?.string
        player.content = entity.attributes["media_content_id"]?.string
        // An Apple TV only says which app is open.
        player.source = entity.attributes["source"]?.string ?? entity.attributes["app_name"]?.string
        player.sources = entity.attributes["source_list"]?.strings ?? []
        player.artwork = entity.attributes["entity_picture"]?.string.flatMap { URL(string: $0) }
        player.progress = SongProgress(entity)
        // The Gallery is where a Samsung's paintings come from.
        let app = sensor.flatMap { $0.isReachable && !["none", "Gallery"].contains($0.state) ? $0.state : nil }
        player.source = player.source ?? app
        player.isInApp = player.isOn && app != nil
        player.isShowingArt = player.isOn && app == nil && art?.state == "on"
        // While the switch can't be reached, only a title or an app tells that somebody is watching.
        if artSwitch != nil, player.state == .idle, player.title == nil, app == nil, art?.state != "off" { player.state = .off }
        if isInput {
            player.title = nil
            player.artist = nil
            player.playlist = nil
            player.content = nil
            player.artwork = nil
            player.progress = nil
        }
        // Sonos lists the speaker that leads the group first.
        player.leader = kind == .speaker ? entity.attributes["group_members"]?.strings?.first ?? id : nil
        let features = entity.attributes["supported_features"]?.number.map { Int($0) } ?? 0
        player.canTurnOn = features & Self.turnOnFeature != 0 || starter != nil
        if kind == .tv { player.canSetVolume = features & Self.setVolumeFeature != 0 }
        return player
    }
}

extension House {
    /// Home Assistant gives most covers as a path on the server, so they need the address that answered.
    func findingArtwork(at server: URL) -> House {
        var house = self
        for index in house.players.indices {
            house.players[index].artwork = house.players[index].artwork.flatMap {
                URL(string: $0.relativeString, relativeTo: server)?.absoluteURL
            }
        }
        return house
    }
}
