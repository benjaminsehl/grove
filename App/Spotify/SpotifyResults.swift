/// What a search found.
struct SpotifyResults: Equatable, Sendable {
    var playlists: [Music] = []
    var albums: [Music] = []
    var songs: [Music] = []

    var isEmpty: Bool { playlists.isEmpty && albums.isEmpty && songs.isEmpty }
}
