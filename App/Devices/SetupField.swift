/// One thing a setup asks for.
struct SetupField: Identifiable, Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case text(isSecret: Bool)
        case number(isWhole: Bool)
        case toggle
        case choice([SetupStep.Choice])
        case choices([SetupStep.Choice])
        /// Something this app has no control for.
        case unknown
    }

    /// Its path in the answer: a field in a section has the section's name first.
    let path: [String]
    let name: String
    let kind: Kind
    var isRequired = true
    /// What it starts out as.
    var value: JSONValue?

    var id: String { path.joined(separator: ".") }

    /// Whether it can stay out of sight, because its value is almost always right.
    var isDetail: Bool { path.last == "port" && value != nil }
}
