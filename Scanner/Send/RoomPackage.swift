import Foundation

/// Gathers what is new about a room since it was last sent, as one zip file.
nonisolated struct RoomPackage: Sendable {
    /// What was sent before: each file and when it last changed.
    private typealias Sent = [String: Date]

    private static let zips = URL.temporaryDirectory.appending(path: "Zips")

    let library: ScanLibrary
    let place: Place

    private var folder: URL { library.roomFolder(for: place) }
    private var record: URL { folder.appending(path: "sent.json") }

    /// Files in the room's folder that are new or changed, by their path inside it.
    func newFiles() -> [String] {
        let sent = lastSent()
        return files().filter { sent[$0.key] != $0.value }.keys.sorted()
    }

    /// Makes the zip. Inside it, folders are the same as on the phone, starting at the home.
    @concurrent
    func zip(_ files: [String]) async throws -> URL {
        let work = Self.zips.appending(path: UUID().uuidString)
        let parts = [place.building, place.floor, place.room].map { $0.replacing("/", with: "-") }
        let top = work.appending(path: parts.joined(separator: " - "))
        let room = parts.reduce(top) { $0.appending(path: $1) }
        defer { try? FileManager.default.removeItem(at: top) }
        for file in files {
            let copy = room.appending(path: file)
            try FileManager.default.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
            // A link takes no space, unlike a copy.
            try FileManager.default.linkItem(at: folder.appending(path: file), to: copy)
        }
        let zip = work.appending(path: top.lastPathComponent + ".zip")
        var coordination: NSError?
        var failure: (any Error)?
        NSFileCoordinator().coordinate(readingItemAt: top, options: .forUploading, error: &coordination) { made in
            do { try FileManager.default.moveItem(at: made, to: zip) } catch { failure = error }
        }
        if let problem = coordination ?? failure { throw problem }
        return zip
    }

    /// Frees the space of zips made before.
    static func removeOldZips() {
        try? FileManager.default.removeItem(at: zips)
    }

    /// Remembers that these files were sent, so the next zip leaves them out.
    func markSent(_ files: [String: Date]) throws {
        try ScanJSON.encode(lastSent().merging(files) { $1 }, formatting: [.sortedKeys]).write(to: record, options: .atomic)
    }

    /// Every file in the room's folder, and when it last changed, to the second.
    func files() -> [String: Date] {
        let base = folder.resolvingSymlinksInPath().path + "/"
        let found = FileManager.default.enumerator(
            at: folder, includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: .skipsHiddenFiles
        )
        var files: [String: Date] = [:]
        for case let file as URL in found ?? .init() where file.lastPathComponent != record.lastPathComponent {
            guard let values = try? file.resourceValues(forKeys: [.contentModificationDateKey, .isRegularFileKey]),
                values.isRegularFile == true, let changed = values.contentModificationDate
            else { continue }
            let path = file.resolvingSymlinksInPath().path.replacing(base, with: "", maxReplacements: 1)
            files[path] = Date(timeIntervalSince1970: changed.timeIntervalSince1970.rounded(.down))
        }
        return files
    }

    private func lastSent() -> Sent {
        (try? ScanJSON.decode(Sent.self, from: Data(contentsOf: record))) ?? [:]
    }
}
