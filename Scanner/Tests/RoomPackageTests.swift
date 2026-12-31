import Foundation
import Testing

@testable import Scanner

struct RoomPackageTests {
    private let package = RoomPackage(
        library: ScanLibrary(root: .temporaryDirectory.appending(path: UUID().uuidString)),
        place: Place(building: "Home", floor: "Main floor", room: "Kitchen")
    )

    @Test func `only new and changed files are sent the next time`() throws {
        try write("details/details.json", age: 100)
        try write("details/stove/front-1.jpg", age: 100)
        #expect(package.newFiles() == ["details/details.json", "details/stove/front-1.jpg"])

        try package.markSent(package.files())
        #expect(package.newFiles().isEmpty)

        try write("details/details.json", age: 50)
        try write("details/stove/back-1.jpg", age: 50)
        #expect(package.newFiles() == ["details/details.json", "details/stove/back-1.jpg"])
    }

    @Test func `the zip is made and leaves the photos in place`() async throws {
        try write("details/stove/front-1.jpg", age: 0)
        let zip = try await package.zip(package.newFiles())

        #expect(zip.lastPathComponent == "Home - Main floor - Kitchen.zip")
        #expect(try Data(contentsOf: zip).starts(with: Data("PK".utf8)))
        #expect(package.newFiles() == ["details/stove/front-1.jpg"])
    }

    @Test func `a room that was sent can be zipped again`() async throws {
        try write("details/stove/front-1.jpg", age: 0)
        try package.markSent(package.files())
        #expect(package.newFiles().isEmpty)

        let zip = try await package.zip(package.files().keys.sorted())
        #expect(try Data(contentsOf: zip).starts(with: Data("PK".utf8)))
    }

    private func write(_ path: String, age: TimeInterval) throws {
        let file = package.library.roomFolder(for: package.place).appending(path: path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("photo".utf8).write(to: file)
        try FileManager.default.setAttributes([.modificationDate: Date.now - age], ofItemAtPath: file.path)
    }
}
