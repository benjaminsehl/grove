import Foundation

/// What the app shares with its widgets, which run on their own: the sign-in and the last known house.
enum AppGroup {
    /// From `Settings.xcconfig`, by way of each program's Info.plist.
    static let id = Bundle.main.object(forInfoDictionaryKey: "AppGroup") as? String ?? ""

    static var folder: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) ?? .applicationSupportDirectory
    }
}
