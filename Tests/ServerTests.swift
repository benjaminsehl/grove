import Testing
@testable import Home

struct ServerTests {
    @Test(arguments: zip(
        ["homeassistant.local:8123", " http://10.0.0.2:8123/ ", "https://home.example.com"],
        ["ws://homeassistant.local:8123/api/websocket", "ws://10.0.0.2:8123/api/websocket", "wss://home.example.com/api/websocket"]
    ))
    func `typed addresses become WebSocket addresses`(address: String, expected: String) {
        #expect(Server(address: address, token: "t")?.webSocketURLs.map(\.absoluteString) == [expected])
    }

    @Test(arguments: ["", "ftp://home", "http://"])
    func `bad addresses are turned down`(address: String) {
        #expect(Server(address: address, token: "t") == nil)
    }

    @Test func `the away address comes second, and is checked when there is one`() {
        let both = Server(address: "home.local", awayAddress: "home.example.ts.net:8123", token: "t")
        #expect(both?.webSocketURLs.map { $0.host() } == ["home.local", "home.example.ts.net"])
        #expect(Server(address: "home.local", awayAddress: "ftp://home", token: "t") == nil)
    }

    @Test func `a token is required`() {
        #expect(Server(address: "homeassistant.local", token: " \n") == nil)
    }
}
