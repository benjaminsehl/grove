import SwiftUI
import WidgetKit

@main
struct HomeApp: App {
    /// Made at launch, so the Watch gets answers even when no screen is showing.
    private let session = Session()
    private let presence = Presence()
    private let spotify = HomeApp.makeSpotify()

    @UIApplicationDelegateAdaptor private var alerts: Alerts
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            MainTabs()
                .environment(session)
                .environment(session.store)
                .environment(session.devices)
                .environment(spotify)
                .environment(presence)
                .onChange(of: scenePhase) { if scenePhase == .active { presence.catchUp() } }
                .onChange(of: scenePhase == .active ? presence.record?.webhook : nil, initial: true) { _, webhook in
                    if webhook != nil { takeAlerts() }
                }
                .modifier(ShowsPlaying(store: session.store, isReal: session.server != nil))
                .modifier(FollowHouse(store: session.store, onLeave: updateGlances))
                .onChange(of: ObjectIdentifier(session.store), initial: true) {
                    // A pretend house plays its music itself.
                    session.store.receiverMusic = spotify.isDemo ? nil : spotify
                }
                .onChange(of: session.devices.changes) { Task { await session.store.readAgain() } }
                .tint(.ember)
        }
    }

    private func takeAlerts() {
        guard let record = presence.record, let server = session.server else { return }
        Task { await alerts.turnOn(for: record, at: server) }
    }

    private static func makeSpotify() -> SpotifyAccount {
        #if DEBUG
        // Shows made-up music for screenshots: launch with `-demoSpotify YES`.
        if UserDefaults.standard.bool(forKey: "demoSpotify") { return SpotifyAccount(demo: .demo) }
        #endif
        return SpotifyAccount()
    }

    /// Tells the widgets, Control Center and the Watch face that the house may have changed.
    private func updateGlances() {
        session.updateWatchFace()
        WidgetCenter.shared.reloadAllTimelines()
        ControlCenter.shared.reloadAllControls()
    }
}
