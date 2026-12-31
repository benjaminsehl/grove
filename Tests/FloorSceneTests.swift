import CoreGraphics
import Foundation
import Testing
@testable import Home

/// These go through every picture of a floor in `MyHouse/Floors`. There can be none.
struct FloorSceneTests {
    @Test func `the pictures of where rain and snow fall can be loaded`() async throws {
        let air = FloorScene.all.compactMap { scene in scene.air.map { scene.url(of: $0) } }
        for url in air { #expect(await FloorMixer().photo(at: url) != nil) }
    }

    @Test func `a floor of unknown rooms has no picture`() {
        #expect(FloorScene.showing(Floor(id: "attic", name: "Attic", rooms: [Room(id: "attic", name: "Attic", lights: [], scenes: [])])) == nil)
    }

    @Test func `every file a picture names is there, and everything sits inside it`() {
        let whole = CGRect(x: 0, y: 0, width: 1, height: 1).insetBy(dx: -0.001, dy: -0.001)
        for scene in FloorScene.all {
            let glows = scene.spaces.flatMap { $0.glows ?? [] }
            let files = [scene.base] + [scene.depths, scene.heights].compactMap(\.self) + glows.map { scene.folder.appending(path: $0.file) }
            let parked = [scene.car?.file, scene.car?.charging.file].compactMap(\.self).map { scene.folder.appending(path: $0) }
            let lights = [scene.day, scene.snow, scene.car?.day].compactMap(\.self)
                .flatMap { [$0.sky, $0.morning, $0.noon, $0.evening, scene.air].compactMap(\.self) }
                .map { scene.folder.appending(path: $0) }
            #expect((files + parked + lights).allSatisfy { FileManager.default.fileExists(atPath: $0.path) })
            let frames = glows.map(\.frame) + [scene.car?.frame, scene.car?.charging.frame].compactMap(\.self)
            #expect(frames.allSatisfy { whole.contains($0) })
            #expect(scene.spaces.allSatisfy { ($0.outlines.joined() + [$0.label]).allSatisfy(whole.contains) })
        }
    }

    @Test func `the dollhouse has daylight, and snow around it`() throws {
        for scene in FloorScene.all where scene.angle == .dollhouse {
            let day = try #require(scene.layers(of: scene.base, isWhite: false))
            #expect(scene.base == scene.folder.appending(path: day.sky))
            // Floors without a garden look the same in snow.
            #expect((scene.layers(of: scene.base, isWhite: true) != day) == scene.isMain)
            #expect(scene.pictures.dropFirst().allSatisfy { scene.layers(of: $0, isWhite: false) == nil || $0 == scene.car.map { scene.url(of: $0.file) } })
        }
    }

    @Test(arguments: [HouseAngle.dollhouse, .above])
    func `the floors line up, at one scale and inside one frame`(angle: HouseAngle) throws {
        let scenes = FloorScene.all.filter { $0.angle == angle }
        guard let house = scenes.first?.house else { return }
        let size = CGSize(width: 400, height: 400 * house.height / house.width)
        for scene in scenes {
            let frame = scene.frame(in: house, of: size), place = try #require(scene.place)
            // Equal but for rounding, since each scene adds the floors up in its own order.
            #expect(abs(scene.house.width - house.width) < 0.001 && abs(scene.house.height - house.height) < 0.001)
            #expect(abs(scene.house.minX - house.minX) < 0.001 && abs(scene.house.minY - house.minY) < 0.001)
            if scene.core == nil { #expect(CGRect(origin: .zero, size: size).insetBy(dx: -0.01, dy: -0.01).contains(frame)) }
            #expect(abs(frame.width / place.width - frame.height / place.height) < 0.01)
            #expect(abs(place.width / place.height - scene.size.width / scene.size.height) < 0.01)
        }
    }
}
