import Foundation

/// Where a setup is.
struct SetupStep: Equatable, Sendable {
    struct Form: Equatable, Sendable {
        let name: String
        var fields: [SetupField]
        /// What is wrong, by field. `base` is about all of them.
        var problems: [String: String] = [:]
    }

    struct Choice: Identifiable, Equatable, Sendable {
        let id: String
        let name: String
    }

    enum Content: Equatable, Sendable {
        case form(Form)
        case menu([Choice])
        /// A web page to sign in on.
        case web(URL)
        /// Home Assistant is busy.
        case busy
        /// Added, as this config entry. Nil when something was only changed.
        case done(entry: String?)
        /// The house has it already, in Home Assistant's words.
        case known(String)
        /// It can't go on, and why.
        case stopped(String)
    }

    let id: Setup.ID
    /// What it sets up, such as `jvc_projector`.
    let kind: String
    var title: String
    /// More about this step, in Home Assistant's words.
    var note: String?
    var content: Content
}

extension SetupStep {
    var form: Form? { if case .form(let form) = content { form } else { nil } }
    var isHomeKitCode: Bool { kind == DeviceKind.homeKit.id && form?.fields.contains { $0.path == ["pairing_code"] } == true }

    var isOver: Bool {
        switch content {
        case .done, .known, .stopped: true
        default: false
        }
    }

    var goesOnByItself: Bool {
        switch content {
        case .busy, .web: true
        default: false
        }
    }
}
