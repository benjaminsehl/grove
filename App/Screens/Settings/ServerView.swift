import SwiftUI

/// The connection to Home Assistant, or the way to make one.
struct ServerView: View {
    @Environment(Session.self) private var session
    @Environment(HouseStore.self) private var store
    @Environment(Presence.self) private var presence

    var body: some View {
        if let server = session.server {
            SettingsPage(title: "Home Assistant", fact: store.status.name, isFine: store.status == .live) {
                SettingsCard {
                    address("Home", server.url)
                    if let away = server.awayURL { address("Away", away) }
                }
                StopButton(name: "Disconnect", question: "Disconnect from Home Assistant?") {
                    // It needs the sign-in to tell the house that it stops.
                    await presence.turnOff(anyway: true)
                    session.disconnect()
                }
            }
        } else {
            SignInForm()
        }
    }

    private func address(_ name: String, _ url: URL) -> some View {
        SettingsRow(name: name, value: url.host() ?? url.absoluteString, opensPage: false)
    }
}

extension HouseStore.Status {
    var name: String {
        switch self {
        case .connecting: "Connecting"
        case .live: "Connected"
        case .offline: "Offline"
        case .refused: "Token refused"
        }
    }

    var needsYou: Bool { self == .offline || self == .refused }
}

#Preview {
    NavigationStack { ServerView() }
        .modifier(DemoPreview())
}
