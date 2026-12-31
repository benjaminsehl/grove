import Observation

/// Which house the app is showing: a real one, or the demo until there is a server to talk to.
@MainActor
@Observable
final class Session {
    private(set) var store: HouseStore
    private(set) var server: Server?
    private(set) var devices: Devices

    private let keychain = ServerKeychain()
    private let archive = HouseArchive()
    private let watch: WatchLink

    init() {
        if let server = keychain.load() {
            self.server = server
            store = HouseStore(service: HomeAssistantService(server: server), archive: archive)
            watch = WatchLink(service: HomeAssistantService(server: server))
            devices = Devices(service: HomeAssistantDevices(server: server))
        } else {
            let demo = DemoHouseService()
            store = HouseStore(service: demo)
            watch = WatchLink(service: demo)
            devices = Devices(service: DemoDevices())
        }
    }

    /// Checks that the server answers and accepts the token, then switches to it.
    func connect(to server: Server) async throws {
        try await HomeAssistantSocket.open(server).close()
        try keychain.save(server)
        archive.delete()
        self.server = server
        store = HouseStore(service: HomeAssistantService(server: server), archive: archive)
        watch.use(HomeAssistantService(server: server))
        devices = Devices(service: HomeAssistantDevices(server: server))
    }

    /// Passes what the app last saw to the Watch face, unless it isn't sure.
    func updateWatchFace() {
        guard store.status == .live, let house = store.house else { return }
        watch.show(HouseGlance(house))
    }

    func disconnect() {
        keychain.delete()
        archive.delete()
        server = nil
        let demo = DemoHouseService()
        store = HouseStore(service: demo)
        watch.use(demo)
        devices = Devices(service: DemoDevices())
    }
}
