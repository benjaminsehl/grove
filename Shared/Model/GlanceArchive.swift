import Foundation

/// The latest glance, kept where both the Watch app and its complication can reach it.
struct GlanceArchive: Sendable {
    var file = AppGroup.folder.appending(path: "glance.json")

    func load() -> HouseGlance? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(HouseGlance.self, from: data)
    }

    /// Keeps the newest: one from the iPhone can arrive late.
    func save(_ glance: HouseGlance) {
        if let saved = load(), saved.seen > glance.seen { return }
        try? JSONEncoder().encode(glance).write(to: file, options: .atomic)
    }
}
