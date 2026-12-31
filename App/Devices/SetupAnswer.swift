import Foundation

/// What Home Assistant says about a setup.
struct SetupAnswer: Decodable, Sendable {
    struct Result: Decodable, Sendable {
        let entry_id: String
    }

    let type: String
    let flow_id: String
    let handler: String
    let step_id: String?
    let data_schema: [[String: JSONValue]]?
    /// By field. A field can have one problem or a few.
    let errors: [String: JSONValue]?
    let description_placeholders: [String: JSONValue]?
    let menu_options: JSONValue?
    let url: String?
    let reason: String?
    let translation_domain: String?
    let result: Result?

    func step(in words: SetupWords) -> SetupStep {
        let name = step_id ?? ""
        let values = (description_placeholders ?? [:]).texts
        return SetupStep(
            id: flow_id, kind: handler, title: words.title, note: words.note(for: name, values), content: content(name, values, words)
        )
    }

    private func content(_ name: String, _ values: [String: String], _ words: SetupWords) -> SetupStep.Content {
        switch type {
        case "form":
            let problems = (errors ?? [:]).compactMapValues { $0.string ?? $0.strings?.first }
            return .form(SetupStep.Form(
                name: name, fields: Self.fields(data_schema ?? [], in: name, words),
                problems: problems.mapValues { words.problem($0, values) }
            ))
        case "menu":
            // A list of steps, or each step with its text.
            let options = menu_options?.strings?.map { ($0, words.choice($0, in: name, values)) }
                ?? menu_options?.object?.sorted { $0.key < $1.key }.map { ($0.key, $0.value.string ?? $0.key) } ?? []
            return .menu(options.map { SetupStep.Choice(id: $0.0, name: $0.1) })
        case "external":
            guard let url = url.flatMap(URL.init(string:)), ["http", "https"].contains(url.scheme) else {
                return .stopped("Its sign-in page has no address.")
            }
            return .web(url)
        case "create_entry":
            return .done(entry: result?.entry_id)
        case "abort":
            let reason = reason ?? ""
            // Changes end this way too.
            guard !reason.hasSuffix("_successful") else { return .done(entry: nil) }
            let text = words.reason(reason, values, from: translation_domain)
            return reason == "already_configured" ? .known(text) : .stopped(text)
        default:
            return .busy
        }
    }

    // MARK: Fields

    private static func fields(
        _ schema: [[String: JSONValue]], in step: String, _ words: SetupWords, section: [String] = []
    ) -> [SetupField] {
        schema.flatMap { field -> [SetupField] in
            guard let name = field["name"]?.string else { return [] }
            let path = section + [name]
            if field["type"] == "expandable" {
                return fields(field["schema"]?.array?.compactMap(\.object) ?? [], in: step, words, section: path)
            }
            // Fixed text, or something Home Assistant fills in itself.
            guard field["type"] != "constant" else { return [] }
            return [SetupField(
                path: path, name: words.field(path, in: step), kind: kind(of: field, words),
                isRequired: field["required"]?.bool ?? false,
                value: field["description"]?.object?["suggested_value"].flatMap { $0 == .null ? nil : $0 } ?? field["default"]
            )]
        }
    }

    private static func kind(of field: [String: JSONValue], _ words: SetupWords) -> SetupField.Kind {
        if let selector = field["selector"]?.object, let (type, settings) = selector.first {
            return kind(of: type, settings.object ?? [:], words)
        }
        switch field["type"]?.string {
        case "string": return .text(isSecret: field["secret"]?.bool ?? isSecret(field["name"]?.string ?? ""))
        case "integer", "positive_int": return .number(isWhole: true)
        case "float": return .number(isWhole: false)
        case "boolean": return .toggle
        case "select": return .choice(choices(field["options"]))
        case "multi_select": return .choices(choices(field["options"]))
        default: return .unknown
        }
    }

    private static func kind(of selector: String, _ settings: [String: JSONValue], _ words: SetupWords) -> SetupField.Kind {
        switch selector {
        case "text" where settings["multiple"]?.bool != true: return .text(isSecret: settings["type"] == "password")
        case "number": return .number(isWhole: false)
        case "boolean": return .toggle
        case "select":
            let key = settings["translation_key"]?.string
            let options = choices(settings["options"]).map { SetupStep.Choice(id: $0.id, name: words.option($0.id, of: key) ?? $0.name) }
            return settings["multiple"]?.bool == true ? .choices(options) : .choice(options)
        case "country":
            let countries = settings["countries"]?.strings ?? Locale.Region.isoRegions.map(\.identifier).filter { $0.count == 2 }
            return .choice(countries.map { SetupStep.Choice(id: $0, name: Locale.current.localizedString(forRegionCode: $0) ?? $0) }
                .sorted { $0.name < $1.name })
        default: return .unknown
        }
    }

    /// Options come as texts, as pairs, as a value with a label, or as one object.
    private static func choices(_ options: JSONValue?) -> [SetupStep.Choice] {
        if let named = options?.object {
            return named.map { SetupStep.Choice(id: $0.key, name: $0.value.string ?? $0.key) }.sorted { $0.name < $1.name }
        }
        return (options?.array ?? []).compactMap { option in
            if let text = option.string { return SetupStep.Choice(id: text, name: text) }
            if let pair = option.strings, pair.count == 2 { return SetupStep.Choice(id: pair[0], name: pair[1]) }
            guard let value = option.object?["value"]?.string else { return nil }
            return SetupStep.Choice(id: value, name: option.object?["label"]?.string ?? value)
        }
    }

    private static func isSecret(_ name: String) -> Bool {
        ["password", "token", "secret", "api_key"].contains { name.contains($0) }
    }
}

extension [String: JSONValue] {
    /// The values that can stand in a text.
    var texts: [String: String] {
        compactMapValues { value in value.string ?? value.number.map { $0.formatted(.number.grouping(.never)) } }
    }
}
