import Foundation

/// One Home Assistant server, the ways to reach it, and the token that opens it.
struct Server: Codable, Equatable, Sendable {
    /// Its address at home.
    let url: URL
    /// Its address from anywhere, such as through Tailscale.
    let awayURL: URL?
    let token: String

    /// Accepts addresses the way people type them, such as `homeassistant.local:8123`. The away address may be blank.
    init?(address: String, awayAddress: String = "", token: String) {
        let token = token.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasAway = !awayAddress.trimmingCharacters(in: .whitespaces).isEmpty
        let awayURL = Self.url(from: awayAddress)
        guard !token.isEmpty, let url = Self.url(from: address), !hasAway || awayURL != nil else { return nil }
        self.url = url
        self.awayURL = awayURL
        self.token = token
    }

    /// The same server, tried through its address from anywhere first.
    var awayFirst: Server {
        awayURL.flatMap { Server(address: $0.absoluteString, awayAddress: url.absoluteString, token: token) } ?? self
    }

    /// The same page or picture at the first address, when it is at the other one.
    func reachable(_ page: URL) -> URL {
        guard let awayURL, page.host() == awayURL.host(), page.port == awayURL.port else { return page }
        var components = URLComponents(url: page, resolvingAgainstBaseURL: false)
        components?.scheme = url.scheme
        components?.host = url.host()
        components?.port = url.port
        return components?.url ?? page
    }

    /// The home address first.
    var webSocketURLs: [URL] {
        [url, awayURL].compactMap { $0.flatMap(Self.webSocketURL) }
    }

    /// The address for everything besides the connection, such as album covers.
    static func webURL(for webSocketURL: URL) -> URL? {
        var components = URLComponents(url: webSocketURL, resolvingAgainstBaseURL: false)
        components?.scheme = webSocketURL.scheme == "wss" ? "https" : "http"
        components?.path = "/"
        return components?.url
    }

    private static func url(from address: String) -> URL? {
        let address = address.trimmingCharacters(in: .whitespaces)
        let full = address.contains("://") ? address : "http://\(address)"
        guard let url = URL(string: full),
              let scheme = url.scheme, ["http", "https"].contains(scheme),
              let host = url.host(), !host.isEmpty
        else { return nil }
        return url
    }

    private static func webSocketURL(for url: URL) -> URL? {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.scheme = url.scheme == "https" ? "wss" : "ws"
        components?.path = "/api/websocket"
        return components?.url
    }
}
