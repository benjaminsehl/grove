import Foundation
import Testing
@testable import Home

struct HouseGlanceTests {
    @Test func `it counts lit rooms and reads the main thermostat`() {
        let glance = HouseGlance(.demo)
        #expect(glance.litRooms == 4)
        #expect(glance.inside == 21)
    }

    @Test func `it shows a door that is not locked before one that is`() {
        var house = House.demo
        #expect(HouseGlance(house).door?.state == .locked)
        house.doors.append(Door(id: "back.door", name: "Back Door", state: .unlocked))
        #expect(HouseGlance(house).door?.id == "back.door")
    }

    @Test func `it reads a glance saved before there were doors`() throws {
        let old = Data(#"{"litRooms": 2, "inside": 20, "seen": 100}"#.utf8)
        let glance = try JSONDecoder().decode(HouseGlance.self, from: old)
        #expect(glance.litRooms == 2)
        #expect(glance.door == nil)
    }

    @Test func `an older glance never replaces a newer one`() {
        let archive = GlanceArchive(file: .temporaryDirectory.appending(path: "\(UUID()).json"))
        defer { try? FileManager.default.removeItem(at: archive.file) }
        let new = HouseGlance(.demo, seen: Date(timeIntervalSinceReferenceDate: 200))
        archive.save(new)
        archive.save(HouseGlance(.demo, seen: Date(timeIntervalSinceReferenceDate: 100)))
        #expect(archive.load() == new)
    }
}
