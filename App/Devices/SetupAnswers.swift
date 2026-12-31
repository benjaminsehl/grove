import Foundation

/// What someone filled in, by field.
struct SetupAnswers: Equatable, Sendable {
    private(set) var values: [SetupField.ID: JSONValue]

    init(_ fields: [SetupField] = []) {
        values = Dictionary(fields.compactMap { field in field.value.map { (field.id, $0) } }) { first, _ in first }
    }

    subscript(field: SetupField) -> JSONValue? {
        get { values[field.id] }
        set { values[field.id] = newValue }
    }

    func isComplete(for fields: [SetupField]) -> Bool {
        fields.allSatisfy { !$0.isRequired || $0.kind == .toggle || answer(to: $0) != nil }
    }

    /// The way Home Assistant wants it. It takes an empty text for an answer, so those are left out.
    func message(for fields: [SetupField]) -> [String: JSONValue] {
        var message: [String: JSONValue] = [:]
        for field in fields {
            guard let last = field.path.last else { continue }
            guard let answer = answer(to: field) ?? (field.kind == .toggle && field.isRequired ? .bool(false) : nil) else { continue }
            if field.path.count > 1 {
                var section = message[field.path[0]]?.object ?? [:]
                section[last] = answer
                message[field.path[0]] = .object(section)
            } else {
                message[last] = answer
            }
        }
        // A section has to be there, even with nothing filled in.
        for field in fields where field.path.count > 1 && message[field.path[0]] == nil { message[field.path[0]] = .object([:]) }
        return message
    }

    private func answer(to field: SetupField) -> JSONValue? {
        guard let value = values[field.id], value != .null else { return nil }
        guard let text = value.string else { return value }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard case .number(let isWhole) = field.kind else { return .string(trimmed) }
        // Text that isn't a number doesn't count as an answer.
        return isWhole ? Int(trimmed).map { .number(Double($0)) } : Double(trimmed).map(JSONValue.number)
    }
}
