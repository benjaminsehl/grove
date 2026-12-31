import Foundation

/// A link shared from Spotify. It works without signing in, for playlists the search doesn't show too.
struct SpotifyLink: Equatable, Sendable {
    /// The kinds that Sonos can play from a link.
    private static let kinds: Set<String> = ["playlist", "album", "track", "episode", "show"]

    let kind: String
    let id: String

    var uri: String { "spotify:\(kind):\(id)" }
    /// Opens in the Spotify app, or on the web without it.
    var page: URL? { URL(string: "https://open.spotify.com/\(kind)/\(id)") }

    /// Accepts `https://open.spotify.com/playlist/abc?si=…`, with or without a language, and `spotify:playlist:abc`.
    init?(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts: [String]
        if text.hasPrefix("spotify:") {
            parts = text.split(separator: ":").map(String.init)
        } else if let url = URL(string: text), url.host() == "open.spotify.com" {
            parts = url.pathComponents
        } else {
            return nil
        }
        guard let kind = parts.dropLast().last, let id = parts.last, Self.kinds.contains(kind),
              !id.isEmpty, id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) })
        else { return nil }
        self.kind = kind
        self.id = id
    }

    /// Asks Spotify for its name and cover.
    func music() async throws -> Music {
        struct Card: Decodable {
            let title: String
            let thumbnail_url: URL?
        }
        var address = URLComponents(string: "https://open.spotify.com/oembed")
        address?.queryItems = [URLQueryItem(name: "url", value: page?.absoluteString)]
        guard let url = address?.url else { throw URLError(.badURL) }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let card = try JSONDecoder().decode(Card.self, from: data)
        return Music(uri: uri, title: card.title, artwork: card.thumbnail_url)
    }
}
