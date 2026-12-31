import CoreGraphics
import Foundation
import Testing
@testable import Home

/// Whether three floors have all the pictures that it takes to grow them on top of each other.
private let canGrow: Bool = {
    let house = House.demo
    return house.picturedFloors.map { FloorScenes($0, of: house, from: .dollhouse).matches.count } == [2, 4, 1]
}()

@MainActor
struct FloorPagerTests {
    @Test func `only the floor in view can be seen, and halfway to the next the lower one is solid`() {
        for isStaged in [false, true] {
            #expect(FloorRise.opacity(at: 0, isStaged: isStaged) == 1 && FloorRise.opacity(at: -0.5, isStaged: isStaged) == 1)
            #expect(FloorRise.opacity(at: 0.5, isStaged: isStaged) == (isStaged ? 1 : 0.5))
            for away in [-2.0, -1, 1, 2] { #expect(FloorRise.opacity(at: away, isStaged: isStaged) == 0) }
        }
    }

    @Test func `the stage draws the two floors that the house is between`() throws {
        let places = try [-0.2, 0, 0.25, 1, 1.75, 2, 3].map { try #require(FloorSheet.pair(at: $0, of: 3)) }
        #expect(places.map(\.upper) == [0, 0, 0, 1, 1, 1, 1])
        #expect(places.map(\.share) == [1, 1, 0.75, 1, 0.25, 0, 0])
        #expect(FloorSheet.pair(at: 0, of: 1) == nil)
    }

    @Test(.enabled(if: canGrow, "The house has no pictures of its floors"))
    func `a print is made for every picture that a change of floors needs, and all of them line up`() async throws {
        let house = House.demo, floors = house.picturedFloors.map { FloorScenes($0, of: house, from: .dollhouse) }
        let light = HouseLight(at: .now, sunrise: nil, sunset: nil, outdoors: nil)
        let looks = floors.flatMap(\.matches).map { FloorLook($0, light: light, car: nil, density: 60) }
        #expect(looks.allSatisfy { $0.width <= Int($0.scene.size.width) && $0.height <= Int($0.scene.size.height) })
        let stage = FloorStage()
        #expect(!stage.isReady(for: floors))
        await stage.update(to: looks)
        #expect(stage.isReady(for: floors))
        // Whole pictures would take three times as much memory.
        let textures = stage.prints.flatMap { print in
            [print.brightness, print.color, print.solidity, print.heights?.tops, print.heights?.reach].compactMap(\.self)
        }
        #expect(textures.reduce(0) { $0 + $1.allocatedSize } < 45_000_000)
        let frame = try #require(floors[0].open?.scene.house)
        let steps = { (position: Double) in
            FloorSheet.sheets(at: position, of: floors, from: stage.prints, house: frame, in: frame.size).map(\.step)
        }
        #expect(steps(0.5) == [.reachesUp, .rises, .arrives, .rises])
        #expect(steps(1.5) == [.reachesUp, .givesWay, .arrives, .rises])
        #expect(Set(floors.compactMap { $0.open?.scene.level }).count == 1)
    }

    @Test func `a hold is never a tap, however late it is noticed`() {
        #expect(RoomPress.outcome(after: 0.1, hasMoved: false) == .tap)
        #expect(RoomPress.outcome(after: 0.25, hasMoved: false) == .tap)
        #expect(RoomPress.outcome(after: 0.35, hasMoved: false) == .hold)
    }

    @Test func `a finger that moves the house never touches a room, however long it stays`() {
        #expect(RoomPress.isMove(CGSize(width: 0, height: 40)) && !RoomPress.isMove(CGSize(width: 4, height: 4)))
        for seconds in [0.1, 0.8, 5] { #expect(RoomPress.outcome(after: seconds, hasMoved: true) == .neither) }
    }

    @Test func `two quick taps open a room, and two slow ones don't`() {
        let first = Date.now
        #expect(!RoomPress.isDouble(first, after: nil))
        #expect(RoomPress.isDouble(first + 0.2, after: first))
        #expect(!RoomPress.isDouble(first + 0.6, after: first))
    }

    @Test func `a pinched picture grows around the fingers`() {
        let frame = CGRect(x: 10, y: 20, width: 100, height: 200)
        #expect(frame.scaled(by: 1, around: .zero) == frame)
        #expect(frame.scaled(by: 2, around: CGPoint(x: 60, y: 20)) == CGRect(x: -40, y: 20, width: 200, height: 400))
    }

    @Test func `pinching far out leaves a room, but not from up close`() {
        #expect(LookGestures.leaves(from: 1, scale: 0.4))
        #expect(!LookGestures.leaves(from: 1, scale: 0.8) && !LookGestures.leaves(from: 0.5, scale: 0.4))
    }

    @Test func `names only show on a floor that is in place`() {
        #expect(FloorRise.labels(at: 0) == 1)
        #expect(FloorRise.labels(at: 0.1) == 0 && FloorRise.labels(at: -0.1) == 0)
    }

    @Test func `a drag keeps the direction it sets off in`() {
        var drag = HouseDrag()
        drag.follow(CGSize(width: 4, height: 15), over: 100)
        drag.follow(CGSize(width: 90, height: 50), over: 100)
        #expect(drag.floors == -0.5 && drag.side == 0)
        drag.follow(CGSize(width: 0, height: 300), over: 100)
        #expect(drag.floors == -1)
        var sideways = HouseDrag()
        sideways.follow(CGSize(width: -20, height: 3), over: 100)
        sideways.follow(CGSize(width: -30, height: 80), over: 100)
        #expect(sideways.floors == 0 && sideways.side == -30)
    }

    @Test func `a house that is let go moves on from where the finger left it`() {
        var move = HouseMove(floor: 1)
        move.follow(CGSize(width: 0, height: -40), over: 100)
        #expect(move.position(among: 3) == 1.4 && move.isHeld)
        var back = move
        move.letGo(toward: CGSize(width: 0, height: -300), over: 100, among: 3, room: 50)
        #expect(move.position(among: 3) == 2 && !move.isHeld)
        back.letGo(toward: nil, over: 100, among: 3, room: 50)
        #expect(back == HouseMove(floor: 1))
        move.follow(CGSize(width: 0, height: -40), over: 100)
        move.letGo(toward: CGSize(width: 0, height: -300), over: 100, among: 3, room: 50)
        #expect(move.floor == 2)
        move.follow(CGSize(width: 30, height: 0), over: 100)
        #expect(move.side(in: 50) == 30)
        move.letGo(toward: CGSize(width: 90, height: 0), over: 100, among: 3, room: 50)
        #expect(move.side(in: 50) == 50 && move.floor == 2)
    }

    @Test func `a room opens its controls, and one that Home Assistant doesn't know opens its picture if it has one`() throws {
        let kitchen = Room(id: "kitchen", name: "Kitchen", lights: [], scenes: [])
        let hall = Room(id: "hall", name: "Hall", lights: [], scenes: [])
        let house = House(floors: [Floor(id: "main", name: "Main", rooms: [kitchen, hall])], scenes: [])
        #expect(house.page(for: kitchen, named: "Kitchen") == .room("kitchen"))
        #expect(house.page(for: kitchen, named: "Kitchen", heading: 0.4) == .room("kitchen", heading: 0.4))
        let landing = house.page(for: Room(id: "hall", name: "Landing", lights: [], scenes: []), named: "Landing")
        #expect(landing == (RoomPicture.folder(named: "Landing") == nil ? .room("hall") : .look("Landing")))
        #expect(house.page(for: nil, named: "Attic") == nil)
    }
}
