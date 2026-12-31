import Foundation

/// The scans on this phone. Each one is a folder: `Scans/Home/Main floor/Kitchen/<start time>/`.
nonisolated struct ScanLibrary: Sendable {
    let root: URL

    /// The library in the app's Documents folder, left out of iCloud backups because it shows the inside of a home.
    static func onThisPhone() throws -> ScanLibrary {
        var root = URL.documentsDirectory.appending(path: "Scans")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try root.setResourceValues(values)
        return ScanLibrary(root: root)
    }

    func folder(for scan: Scan) -> URL {
        let time = scan.startedAt.formatted(
            Date.VerbatimFormatStyle(
                format: "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)).\(minute: .twoDigits).\(second: .twoDigits)",
                timeZone: .current,
                calendar: Calendar(identifier: .gregorian)
            )
        )
        return scansFolder(for: scan.place).appending(path: time)
    }

    /// Everything about one room: its scans, and its details.
    func roomFolder(for place: Place) -> URL {
        floorFolder(for: place).appending(path: Self.fileName(place.room))
    }

    /// The things in a room, with their photos, notes and sizes.
    func detailsFolder(for place: Place) -> URL {
        roomFolder(for: place).appending(path: "details")
    }

    /// Rooms that have a folder on this phone, whether or not the plans know them.
    func rooms(on floor: Place) -> [String] {
        let folders = try? FileManager.default.contentsOfDirectory(
            at: floorFolder(for: floor), includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles
        )
        return (folders ?? []).filter(\.hasDirectoryPath).map(\.lastPathComponent).sorted()
    }

    private func scansFolder(for place: Place) -> URL {
        guard let thing = place.thing else { return roomFolder(for: place) }
        return detailsFolder(for: place).appending(path: thing).appending(path: "walk-around")
    }

    private func floorFolder(for place: Place) -> URL {
        root.appending(path: Self.fileName(place.building)).appending(path: Self.fileName(place.floor))
    }

    func save(_ scan: Scan) throws {
        let folder = folder(for: scan)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try ScanJSON.encode(scan, formatting: [.prettyPrinted, .sortedKeys]).write(to: folder.appending(path: "scan.json"), options: .atomic)
    }

    /// Every scan on the phone, newest first.
    func scans() -> [Scan] {
        let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)
        let records = (files?.compactMap { $0 as? URL } ?? []).filter { $0.lastPathComponent == "scan.json" }
        return records
            .compactMap { try? ScanJSON.decode(Scan.self, from: Data(contentsOf: $0)) }
            .sorted { $0.startedAt > $1.startedAt }
    }

    private static func fileName(_ name: String) -> String {
        name.replacing("/", with: "-")
    }
}
