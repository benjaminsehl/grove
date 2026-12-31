import Foundation

/// The last known house, kept on the phone so the app never opens on a spinner and widgets know its rooms.
struct HouseArchive: Sendable {
    /// The demo house as the widgets left it.
    static let demo = HouseArchive(file: AppGroup.folder.appending(path: "demo-house.json"))

    var file = AppGroup.folder.appending(path: "house.json")

    func load() -> House? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(House.self, from: data)
    }

    func save(_ house: House) {
        let folder = file.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(house).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func delete() {
        try? FileManager.default.removeItem(at: file)
    }
}
