import SwiftUI

@main
struct HomeWatchApp: App {
    private let store: HouseStore
    private let phone: PhoneSession

    init() {
        let phone = PhoneSession()
        self.phone = phone
        store = Self.makeStore(phone)
    }

    var body: some Scene {
        WindowGroup {
            WatchHome()
                .environment(store)
                .modifier(FollowHouse(store: store, onLeave: refreshFace))
                .tint(.glow)
        }
        // The iPhone sent news for the Watch face.
        .backgroundTask(.watchConnectivity) { await phone.finishReceiving() }
    }

    private static func makeStore(_ phone: PhoneSession) -> HouseStore {
        #if DEBUG
        // Shows the demo house without an iPhone, for screenshots: launch with `-demoHouse YES`.
        if UserDefaults.standard.bool(forKey: "demoHouse") { return HouseStore(service: DemoHouseService()) }
        #endif
        return HouseStore(service: PhoneHouseService(phone: phone), archive: HouseArchive())
    }

    private func refreshFace() {
        guard store.status == .live, let house = store.house else { return }
        WatchFace.show(HouseGlance(house))
    }
}
