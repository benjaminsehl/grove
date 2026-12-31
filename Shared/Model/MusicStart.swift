/// A moment in some music.
struct MusicStart: Equatable, Sendable {
    /// Spotify's own name for the song.
    let song: String
    let second: Double
}
