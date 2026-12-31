import Foundation

/// What Spotify gave the app after signing in. The access token lasts an hour, and the other one gets a new one.
struct SpotifyTokens: Codable, Equatable, Sendable {
    /// What Spotify's token address answers.
    struct Reply: Decodable {
        let access_token: String
        /// Left out when the old one still works.
        let refresh_token: String?
        let expires_in: Double
        /// What the person allowed, separated by spaces.
        let scope: String?

        func tokens(at now: Date, keeping old: SpotifyTokens?) -> SpotifyTokens? {
            (refresh_token ?? old?.refresh).map {
                SpotifyTokens(access: access_token, refresh: $0, expires: now + expires_in, scopes: scope ?? old?.scopes)
            }
        }
    }

    let access: String
    let refresh: String
    let expires: Date
    /// Nil for a sign-in from before the app kept this.
    var scopes: String?

    func covers(_ wanted: String) -> Bool {
        Set(wanted.split(separator: " ")).isSubset(of: (scopes ?? "").split(separator: " "))
    }

    /// A minute early, so it doesn't run out on the way.
    func isFresh(at now: Date) -> Bool { now < expires - 60 }
}
