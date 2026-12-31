import Foundation
import Testing

@testable import Scanner

struct DetailsTests {
    private let rug = WantedThing(name: "Persian rug", kind: .rug)
    private var room: WantedRoom { WantedRoom(things: [rug], measure: ["Length"]) }

    @Test func `suggesting again keeps photos and doesn't add twice`() {
        var details = RoomDetails()
        details.suggest(room)
        details.things[0].photos = [photo("Edge")]
        details.things[0].name = "Red rug"
        details.suggest(room)

        #expect(details.things.map(\.name) == ["Red rug"])
        #expect(details.things[0].photos.count == 1)
        #expect(details.measurements.count == 1)
    }

    @Test func `a removed thing isn't suggested again`() {
        var details = RoomDetails()
        details.suggest(room)
        details.remove(details.things[0])
        details.suggest(room)
        #expect(details.things.isEmpty)
    }

    @Test func `two things with one name keep their photos apart`() {
        var details = RoomDetails()
        let folders = (0..<3).map { _ in details.add("Sam’s chair", kind: .furniture).folder }
        #expect(folders == ["sams-chair", "sams-chair-2", "sams-chair-3"])
    }

    @Test func `progress counts the shots that are taken or skipped`() {
        var details = RoomDetails()
        details.suggest(room)
        #expect(details.progress == 0)
        details.things[0].photos = [photo("Edge"), photo("Edge")]
        #expect(details.missingShots == 2)
        details.things[0].skipped = ["Straight down"]
        #expect(details.progress == 0.5)
    }

    @Test func `walking around a chair shows its sides but not its fabric`() {
        var chair = Thing(name: "Chair", kind: .furniture, folder: "chair")
        chair.walkAroundPhotos = 40
        #expect(chair.missing.map(\.name) == ["Material close-up"])
    }

    @Test func `every room indoors has a list that names each thing once`() {
        for floor in Building.home.floors where !["Attic", "Garage"].contains(floor.name) {
            for name in floor.rooms {
                let wanted = WantedRoom.at(Place(building: "Home", floor: floor.name, room: name))
                #expect(!wanted.things.isEmpty && !wanted.measure.isEmpty, "\(name)")
                #expect(Set(wanted.things.map { RoomDetails.folder(named: $0.name) }).count == wanted.things.count, "\(name)")
            }
        }
    }

    @Test func `every list belongs to a room`() {
        let rooms = Building.home.floors.flatMap { floor in floor.rooms.map { "Home/\(floor.name)/\($0)" } }
        #expect(WantedRoom.lists.keys.filter { $0.contains("/") && !rooms.contains($0) } == [])
    }

    @Test func `a room's own list replaces the usual parts, except the ones already used`() throws {
        var details = RoomDetails()
        details.suggest(.anyRoom)
        details.things[0].note = "Off-white"
        let used = details.things[0].name
        details.suggest(room)
        #expect(details.things.map(\.name) == [used, "Persian rug"])
        #expect(details.measurements.map(\.name) == ["Length"])

        _ = details.add("Ceiling", kind: .ceiling)
        details.suggest(room)
        #expect(details.things.last?.name == "Ceiling")
    }

    @Test func `a room's list can say which photos a thing needs`() {
        var details = RoomDetails()
        details.suggest(WantedRoom(things: [WantedThing(name: "Bench", kind: .furniture, shots: [Shot("Close-up", "The weave.")])]))
        #expect(details.things[0].missing.map(\.name) == ["Close-up"])
    }

    private func photo(_ shot: String) -> DetailPhoto {
        DetailPhoto(file: UUID().uuidString, shot: shot, width: 1, height: 1, source: .camera)
    }
}
