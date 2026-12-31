/// One picture a thing needs, and how to take it.
nonisolated struct Shot: Codable, Equatable, Sendable {
    /// For photos that aren't one of the shots a thing needs.
    static let extra = Shot("Extra", "Anything else worth seeing.")

    let name: String
    let hint: String

    init(_ name: String, _ hint: String) {
        self.name = name
        self.hint = hint
    }
}
