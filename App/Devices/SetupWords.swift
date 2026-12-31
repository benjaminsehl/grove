import Foundation

/// Home Assistant's texts for one integration's setup.
struct SetupWords: Sendable {
    /// Plainer words than Home Assistant's own.
    private static let plain = ["host": "Address", "ip_address": "Address", "pairing_code": "HomeKit code"]
    /// Setups whose fields say enough by themselves.
    private static let clear: Set<String> = [DeviceKind.homeKit.id, "jvc_projector"]

    /// The integration, such as `jvc_projector`.
    let kind: String
    /// By its whole path, such as `component.jvc_projector.config.error.cannot_connect`.
    let texts: [String: String]

    var title: String { texts["component.\(kind).title"] ?? Self.readable(kind) }

    func note(for step: String, _ values: [String: String]) -> String? {
        Self.clear.contains(kind) ? nil : text("step.\(step).description", values)
    }

    func field(_ path: [String], in step: String) -> String {
        guard let last = path.last else { return "" }
        if let plain = Self.plain[last] { return plain }
        let place = path.count > 1 ? "step.\(step).sections.\(path[0])" : "step.\(step)"
        return text("\(place).data.\(last)") ?? Self.readable(last)
    }

    func problem(_ code: String, _ values: [String: String]) -> String {
        // Home Assistant also sends finished sentences, for values that can't be right.
        text("error.\(code)", values) ?? (code.contains(" ") ? code : Self.readable(code))
    }

    func reason(_ code: String, _ values: [String: String], from other: String?) -> String {
        text("abort.\(code)", values) ?? other.flatMap { texts["component.\($0).config.abort.\(code)"] }.map { Self.fill($0, values) }
            ?? Self.readable(code)
    }

    func choice(_ option: String, in step: String, _ values: [String: String]) -> String {
        text("step.\(step).menu_options.\(option)", values) ?? Self.readable(option)
    }

    func option(_ value: String, of selector: String?) -> String? {
        selector.flatMap { texts["component.\(kind).selector.\($0).options.\(value)"] }
    }

    /// The name of something that was found, such as "Living Room TV". `values` come from what it said about itself.
    func foundName(_ values: [String: String]) -> String {
        let name = values["name"] ?? text("flow_title", values) ?? title
        // Cameras join the words of their name, as in "Camera-Hub-G2HPro".
        return name.contains(" ") ? name : name.replacing("-", with: " ")
    }

    private func text(_ path: String, _ values: [String: String] = [:]) -> String? {
        guard let text = texts["component.\(kind).config.\(path)"], !text.isEmpty else { return nil }
        return Self.fill(text, values)
    }

    private static func fill(_ text: String, _ values: [String: String]) -> String {
        values.reduce(text) { $0.replacing("{\($1.key)}", with: $1.value) }
    }

    /// "Access token" for `access_token`.
    private static func readable(_ key: String) -> String {
        let words = key.replacing("_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }
}
