import Foundation
import Testing

@testable import Scanner

struct ScanLibraryTests {
    private let library = ScanLibrary(root: .temporaryDirectory.appending(path: UUID().uuidString))
    private let kitchen = Place(building: "Home", floor: "Main floor", room: "Kitchen")

    @Test func `a saved scan can be read back`() throws {
        var check = DepthCheck()
        check.add(Data([2, 0]))
        var scan = Scan(place: kitchen, depthCheck: check)
        scan.finishedAt = .now
        scan.photoCount = 42
        try library.save(scan)

        let read = try #require(library.scans().first)
        #expect(read.id == scan.id)
        #expect(read.place == kitchen)
        #expect(read.depthCheck == check)
        #expect(read.photoCount == 42)
        #expect(read.finishedAt != nil)
    }

    @Test func `scans come newest first`() throws {
        let old = Scan(place: kitchen, startedAt: Date(timeIntervalSince1970: 1_000))
        let new = Scan(place: kitchen, startedAt: Date(timeIntervalSince1970: 2_000))
        try library.save(old)
        try library.save(new)

        #expect(library.scans().map(\.id) == [new.id, old.id])
    }

    @Test func `a slash in a room name stays in the name`() {
        let scan = Scan(place: Place(building: "Home", floor: "Basement", room: "Bar/Sink"))

        #expect(library.folder(for: scan).deletingLastPathComponent().lastPathComponent == "Bar-Sink")
    }

    @Test(arguments: Building.all)
    func `no place is listed twice`(building: Building) {
        #expect(Set(building.floors.map(\.name)).count == building.floors.count)
        #expect(Set(building.outside).count == building.outside.count)
        for floor in building.floors {
            #expect(Set(floor.rooms).count == floor.rooms.count)
        }
    }
}
