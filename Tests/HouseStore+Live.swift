@testable import Home

extension HouseStore {
    /// A store that has heard from its house, and gives up on an answer quickly.
    static func live(_ service: any HouseService) async throws -> HouseStore {
        let store = HouseStore(service: service, responseTimeout: .milliseconds(200))
        Task { await store.run() }
        try await eventually { store.status == .live }
        return store
    }
}
