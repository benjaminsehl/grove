/// Which entities make up a JVC projector.
struct ProjectorBlueprint: Sendable {
    private static let platform = "jvc_projector"

    /// The integration switches the projector through a remote.
    private let remote: String
    /// Tells when the picture is ready. The remote already says "on" while the lamp warms up.
    private let status: String?

    init?(among visible: [Registry.Entity]) {
        let own = visible.filter { $0.platform == Self.platform }
        guard let remote = own.first(where: { $0.domain == "remote" }) else { return nil }
        self.remote = remote.entity_id
        // The integration names its status sensor "power".
        status = own.first { $0.domain == "sensor" && $0.translation_key == "power" }?.entity_id
    }

    var entityIDs: [String] { [remote, status].compactMap { $0 } }

    func projector(from states: [String: EntityState]) -> Projector {
        Projector(
            id: remote, state: Projector.State(states[remote]), change: Projector.Change(status.flatMap { states[$0] })
        )
    }
}
