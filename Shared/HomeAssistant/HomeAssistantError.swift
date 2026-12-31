import Foundation

enum HomeAssistantError: LocalizedError, Equatable {
    case tokenRefused
    case notConnected
    case unexpectedMessage
    case commandFailed(String)

    var errorDescription: String? {
        switch self {
        case .tokenRefused: "Home Assistant didn’t accept that token."
        case .notConnected: "Home Assistant isn’t connected."
        case .unexpectedMessage: "Home Assistant sent something this app doesn’t understand."
        case .commandFailed(let message): message
        }
    }
}
