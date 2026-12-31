import Foundation

/// Keeps a room's signs on this Mac, a file for each day (UTC) with one line for each piece of video.
public struct SignBook: Sendable {
    private static let day: Int64 = 24 * 3_600_000
    private static let keepDays: Int64 = 30

    private let folder: URL

    public init(camera: String, in folder: URL) throws {
        self.folder = folder.appending(path: camera, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: self.folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }

    public func add(_ signs: Signs) throws {
        let file = file(of: signs.start / Self.day)
        if !FileManager.default.fileExists(atPath: file.path) {
            _ = FileManager.default.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600])
            try forget(before: signs.start / Self.day - Self.keepDays)
        }
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: JSONEncoder().encode(signs) + Data("\n".utf8))
    }

    /// Everything since a time, in order. A line that a crash cut short is left out.
    public func signs(since time: Int64) throws -> [Signs] {
        try days().filter { $0 >= time / Self.day }.flatMap { day in
            try Data(contentsOf: file(of: day)).split(separator: UInt8(ascii: "\n"))
                .compactMap { try? JSONDecoder().decode(Signs.self, from: $0) }
                .filter { $0.end > time }
        }
    }

    private func forget(before day: Int64) throws {
        for old in try days() where old < day { try FileManager.default.removeItem(at: file(of: old)) }
    }

    private func days() throws -> [Int64] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .filter { $0.hasSuffix(".jsonl") }.compactMap { Int64($0.dropLast(6)) }.sorted()
    }

    private func file(of day: Int64) -> URL { folder.appending(path: "\(day).jsonl") }
}
