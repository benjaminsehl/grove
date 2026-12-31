import Foundation

/// How Spotify knows this app. It is registered at https://developer.spotify.com/dashboard.
enum SpotifyApp {
    /// From `Settings.xcconfig`. Not a secret: it is part of every sign-in address.
    static let clientID = Bundle.main.object(forInfoDictionaryKey: "SpotifyClientID") as? String ?? ""
    static let callbackScheme = "grove-spotify"
    static let callback = "\(callbackScheme)://callback"
    static let scopes = "\(libraryScopes) \(playbackScopes)"
    static let libraryScopes = "playlist-read-private playlist-read-collaborative user-library-read "
        + "user-read-recently-played user-read-currently-playing"
    /// To play in the theatre. The other speakers get their music through Home Assistant.
    static let playbackScopes = "user-read-playback-state user-modify-playback-state"
}
