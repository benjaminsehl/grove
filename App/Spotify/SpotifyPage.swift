import Foundation

extension Music {
    /// Where it is on Spotify.
    var spotifyPage: URL? { SpotifyLink(uri)?.page }
}

extension MediaPlayer {
    /// The song on Spotify. Nil for music from elsewhere, and when the speaker doesn't say which song it is.
    var spotifySong: SpotifyLink? {
        // Sonos wraps it: `x-sonos-spotify:spotify%3atrack%3aabc?sid=9`.
        content?.removingPercentEncoding?.firstMatch(of: /spotify:(track|episode):[A-Za-z0-9]+/)
            .flatMap { SpotifyLink(String($0.output.0)) }
    }

    /// The song on Spotify, or Spotify itself when the speaker doesn't say which song. Nil for music from elsewhere.
    var spotifyPage: URL? {
        guard content?.contains("spotify") == true else { return nil }
        return spotifySong?.page ?? URL(string: "https://open.spotify.com")
    }
}
