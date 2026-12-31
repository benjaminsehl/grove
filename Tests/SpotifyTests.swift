import Foundation
import Testing
@testable import Home

struct SpotifyTests {
    @Test(arguments: [
        "https://open.spotify.com/playlist/abc123?si=xyz", "https://open.spotify.com/intl-fr/playlist/abc123",
        "spotify:playlist:abc123", "  https://open.spotify.com/playlist/abc123\n",
    ])
    func `a shared link becomes a name that Sonos understands`(link: String) {
        #expect(SpotifyLink(link)?.uri == "spotify:playlist:abc123")
    }

    @Test(arguments: [
        "", "dinner", "https://example.com/playlist/abc123", "https://open.spotify.com/artist/abc123",
        "https://open.spotify.com/playlist/", "spotify:playlist:a b",
    ])
    func `anything else isn't a link`(text: String) {
        #expect(SpotifyLink(text) == nil)
    }

    @Test func `signing in sends only a hash, and takes only its own answer`() throws {
        let signIn = SpotifySignIn()
        let url = try #require(signIn.url)
        #expect(!url.absoluteString.contains(signIn.verifier))
        #expect(url.absoluteString.contains("code_challenge_method=S256"))
        #expect(signIn.verifier.count == 64)
        let own = try #require(URL(string: "\(SpotifyApp.callback)?code=c&state=\(signIn.state)"))
        let other = try #require(URL(string: "\(SpotifyApp.callback)?code=c&state=else"))
        #expect(signIn.code(from: own) == "c")
        #expect(signIn.code(from: other) == nil)
    }

    @Test func `the old sign-in is kept when Spotify doesn't send a new one`() throws {
        let now = Date(timeIntervalSince1970: 0)
        let reply = try decode(SpotifyTokens.Reply.self, #"{"access_token": "a", "expires_in": 3600}"#)
        let old = SpotifyTokens(access: "x", refresh: "old", expires: now, scopes: "read")
        let tokens = try #require(reply.tokens(at: now, keeping: old))
        #expect(tokens == SpotifyTokens(access: "a", refresh: "old", expires: now + 3600, scopes: "read"))
        #expect(tokens.isFresh(at: now + 3000))
        #expect(!tokens.isFresh(at: now + 3590))
        #expect(reply.tokens(at: now, keeping: nil) == nil)
    }

    @Test func `a sign-in from before the app asked for more doesn't cover it`() {
        let tokens = SpotifyTokens(access: "a", refresh: "r", expires: now, scopes: "playlists albums")
        #expect(tokens.covers("albums playlists"))
        #expect(!tokens.covers("albums recent"))
        #expect(!SpotifyTokens(access: "a", refresh: "r", expires: now).covers("albums"))
    }

    @Test func `recent songs become the playlists and albums they came from, each once`() throws {
        let song = #"{"name": "T", "uri": "spotify:track:1", "artists": [], "album": {"name": "L", "uri": "spotify:album:1", "artists": []}}"#
        let page = try decode(SpotifyReply.Page<SpotifyReply.Played>.self, """
        {"next": null, "items": [
          {"track": \(song), "context": {"uri": "spotify:playlist:mine"}},
          {"track": \(song), "context": {"uri": "spotify:playlist:mine"}},
          {"track": \(song), "context": {"uri": "spotify:playlist:unknown"}},
          {"track": \(song), "context": null}]}
        """)
        let mine = Music(uri: "spotify:playlist:mine", title: "Mine")
        let recent = SpotifyLibrary.recent(page.items.compactMap { $0 }, playlists: [mine])
        #expect(recent.map(\.uri) == ["spotify:playlist:mine", "spotify:album:1"])
    }

    @MainActor
    @Test func `what plays is found by the title that the speaker gives`() async {
        let spotify = SpotifyAccount(demo: SpotifyLibrary(playlists: [Music(uri: "spotify:playlist:1", title: "Mine")]))
        let started = Music(uri: "spotify:playlist:2", title: "Started here")
        #expect(await spotify.source(of: player(playlist: "Mine"), known: [started])?.uri == "spotify:playlist:1")
        #expect(await spotify.source(of: player(playlist: "Started here"), known: [started]) == started)
        #expect(await spotify.source(of: player(playlist: "Radio"), known: [started]) == nil)
    }

    private func player(playlist: String) -> MediaPlayer {
        MediaPlayer(id: "a", name: "A", kind: .speaker, playlist: playlist)
    }

    @Test func `a search skips the gaps that Spotify leaves`() throws {
        let reply = try decode(SpotifyReply.Search.self, """
        {"playlists": {"next": null, "items": [null, {"name": "P", "uri": "spotify:playlist:1", "images": null,
          "owner": {"display_name": "Ann"}}, {"name": "Q", "uri": "spotify:playlist:2",
          "images": [{"url": "https://covers.example.com/q"}], "owner": null, "items": {"total": 12}}]},
         "albums": {"next": null, "items": []},
         "tracks": {"next": null, "items": [{"name": "T", "uri": "spotify:track:1", "artists": [{"name": "A"}, {"name": "B"}],
          "album": {"name": "L", "uri": "spotify:album:1", "artists": [], "images": [{"url": "https://covers.example.com/l"}]}}]}}
        """)
        #expect(reply.results == SpotifyResults(
            playlists: [
                Music(uri: "spotify:playlist:1", title: "P", detail: "Ann"),
                Music(uri: "spotify:playlist:2", title: "Q", detail: "12 songs", artwork: URL(string: "https://covers.example.com/q")),
            ],
            songs: [Music(uri: "spotify:track:1", title: "T", detail: "A, B", artwork: URL(string: "https://covers.example.com/l"))]
        ))
    }

    @Test(arguments: zip(
        ["x-sonos-spotify:spotify%3atrack%3aabc?sid=9&flags=8232&sn=1", "spotify:track:abc", "x-sonos-vli:RINCON_1:2,spotify:f00"],
        ["https://open.spotify.com/track/abc", "https://open.spotify.com/track/abc", "https://open.spotify.com"]
    ))
    func `a song from Spotify links back to it`(content: String, page: String) {
        let player = MediaPlayer(id: "a", name: "A", kind: .speaker, content: content)
        #expect(player.spotifyPage?.absoluteString == page)
    }

    @Test func `a song from elsewhere has no link to Spotify`() {
        #expect(MediaPlayer(id: "a", name: "A", kind: .speaker, content: "x-rincon-mp3radio://radio").spotifyPage == nil)
        #expect(MediaPlayer(id: "a", name: "A", kind: .speaker).spotifyPage == nil)
    }

    @Test func `a used-up quota stops at once, and a busy moment is tried again a few times`() {
        let quota = #"{"error": {"status": 429, "message": "Too many requests", "reason": "QUOTA_EXCEEDED"}}"#
        let busy = #"{"error": {"status": 429, "message": "Too many requests"}}"#
        #expect(step(429, quota, retryAfter: 5) == .stop(.resting(until: now + 5)))
        #expect(step(429, quota) == .stop(.resting(until: now + 3600)))
        #expect(step(429, busy, retryAfter: 5) == .retry(after: 5))
        #expect(step(429, busy, retryAfter: 5, attempt: 3) == .stop(.failed))
        // Nobody waits minutes for a search.
        #expect(step(429, busy, retryAfter: 600) == .stop(.resting(until: now + 600)))
    }

    @Test func `every other answer has its own next step`() {
        #expect(step(200) == .read)
        #expect(step(401) == .renewSignIn)
        #expect(step(403) == .stop(.turnedDown))
        #expect(step(404) == .stop(.failed))
        #expect(step(503, attempt: 2) == .retry(after: 4))
        #expect(step(503, attempt: 3) == .stop(.failed))
    }

    private let now = Date(timeIntervalSince1970: 0)

    private func step(
        _ status: Int, _ body: String = "", retryAfter: TimeInterval? = nil, attempt: Int = 0
    ) -> SpotifyNextStep {
        SpotifyNextStep(status: status, body: Data(body.utf8), retryAfter: retryAfter, attempt: attempt, now: now)
    }

    private func decode<Value: Decodable>(_ type: Value.Type, _ json: String) throws -> Value {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }
}
