/// Plays Spotify on the theatre's receiver. Home Assistant can't give a receiver a playlist, so Spotify has to do it.
@MainActor
protocol ReceiverMusic: AnyObject {
    /// - Parameter start: Where to come in. Nil starts the music from its beginning.
    func play(_ music: Music, from start: MusicStart?, isShuffled: Bool, on receiver: MediaPlayer) async throws
}
