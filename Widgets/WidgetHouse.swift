import WidgetKit

/// The house as widgets and controls reach it: through the app's sign-in, or a demo until there is one.
struct WidgetHouse {
    /// The house as last seen, for its rooms and scenes. Its lights may have changed since.
    let known: House?
    private let server: Server?

    init() {
        server = ServerKeychain().load()
        known = server == nil ? HouseArchive.demo.load() ?? .demo : HouseArchive().load()
    }

    /// The house with its lights as they are now.
    func current() async throws -> House {
        try await visit().house()
    }

    func perform(_ command: @escaping @Sendable (House) -> HouseCommand?) async throws {
        defer {
            WidgetCenter.shared.reloadAllTimelines()
            ControlCenter.shared.reloadAllControls()
        }
        let house = try await visit().perform(command)
        // The demo has no server to remember it.
        if server == nil { HouseArchive.demo.save(house) }
    }

    private func visit() throws -> HouseVisit {
        guard let known else { throw HomeAssistantError.notConnected }
        guard let server else { return HouseVisit(service: DemoHouseService(house: known)) }
        return HouseVisit(service: HomeAssistantService(server: server, known: known))
    }
}
