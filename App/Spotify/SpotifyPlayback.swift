/// What to play, as Spotify's Web API wants to hear it.
/// https://developer.spotify.com/documentation/web-api/reference/start-a-users-playback
struct SpotifyPlayback: Encodable, Equatable {
    struct Offset: Encodable, Equatable {
        let uri: String
    }

    /// A playlist or an album.
    var context_uri: String?
    /// Songs on their own.
    var uris: [String]?
    var offset: Offset?
    var position_ms: Int?

    init(_ music: Music, from start: MusicStart? = nil) {
        position_ms = start.map { Int($0.second * 1000) }
        if ["track", "episode"].contains(SpotifyLink(music.uri)?.kind) {
            uris = [music.uri]
        } else {
            context_uri = music.uri
            offset = start.map { Offset(uri: $0.song) }
        }
    }
}
