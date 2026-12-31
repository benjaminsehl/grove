import CryptoKit
import Foundation

/// One sign-in to Spotify. A random secret stays here and only its hash is sent ahead, so nobody else can finish it.
/// https://developer.spotify.com/documentation/web-api/tutorials/code-pkce-flow
struct SpotifySignIn: Sendable {
    let verifier = Self.random()
    let state = Self.random()

    var url: URL? {
        var components = URLComponents(string: "https://accounts.spotify.com/authorize")
        components?.queryItems = [
            URLQueryItem(name: "client_id", value: SpotifyApp.clientID),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: SpotifyApp.callback),
            URLQueryItem(name: "scope", value: SpotifyApp.scopes),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: Self.base64(Data(SHA256.hash(data: Data(verifier.utf8))))),
        ]
        return components?.url
    }

    /// The code to trade for a token, if the answer belongs to this sign-in.
    func code(from callback: URL) -> String? {
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard items.first(where: { $0.name == "state" })?.value == state else { return nil }
        return items.first { $0.name == "code" }?.value
    }

    private static func random() -> String {
        base64(Data((0..<48).map { _ in UInt8.random(in: .min ... .max) }))
    }

    /// Base64 with the characters that are safe in an address.
    private static func base64(_ data: Data) -> String {
        data.base64EncodedString().replacing("+", with: "-").replacing("/", with: "_").replacing("=", with: "")
    }
}
