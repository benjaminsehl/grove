import CoreGraphics
import Foundation
import simd

/// A finished picture of one floor, and what each room's lights add to it.
/// Places and sizes run from 0 to 1 across the picture.
struct FloorScene: Decodable, Equatable, Sendable {
    /// Every floor that has a picture.
    static let all: [FloorScene] = {
        let folders = Bundle.main.resourceURL.flatMap {
            try? FileManager.default.contentsOfDirectory(at: $0.appending(path: "Floors"), includingPropertiesForKeys: nil)
        }
        return (folders ?? []).compactMap { try? FloorScene(folder: $0) }
    }()

    /// Nil for a picture of a single room from somewhere else.
    let angle: HouseAngle?
    let size: CGSize
    /// Where the picture sits in the house, in metres. It is the same for every floor, so they line up.
    let place: CGRect?
    /// The part that has to fit on the screen. The garden around it fades out and may run past the edge.
    let core: CGRect?
    /// How to put the picture back into the house, to fly through it.
    let relief: Relief?
    /// How many metres down the screen the picture goes when its floor is in view, so that floor is in the middle.
    let level: CGFloat?
    /// Nil for the usual picture of a floor.
    let role: Role?
    /// How the floor grows on top of the one below.
    let rise: Rise?
    /// The car in the garage, for when it's there.
    let car: ParkedCar?
    /// The floor in daylight, and with snow around it. Without them it is one picture in dim light.
    let day, snow: Sunlit?
    /// Where rain and snow can be seen to fall: outside of the walls.
    let air: String?
    let spaces: [Space]
    private(set) var folder = URL(filePath: "/")

    #if os(watchOS)
    /// A Watch can't read WebP.
    private static let baseFile = "base.heic"
    #else
    private static let baseFile = "base.webp"
    #endif

    var base: URL { url(of: day?.sky ?? Self.baseFile) }
    var heights: URL? { rise.map { url(of: $0.file) } }
    var depths: URL? { relief.map { url(of: $0.file) } }

    /// The same for a picture that two floors share, so it is only in memory once.
    func url(of file: String) -> URL { folder.appending(path: file).standardizedFileURL }

    /// Every picture it takes to show the floor, whatever its lights do.
    var pictures: [URL] {
        let files = [car?.file, car?.charging.file].compactMap(\.self) + spaces.flatMap { $0.glows ?? [] }.map(\.file)
        return [base] + (files + [air].compactMap(\.self)).map(url)
    }

    /// The pictures that make up another one in a certain light. Nil for a picture that has only one.
    func layers(of picture: URL, isWhite: Bool) -> Sunlit? {
        if picture == base { return isWhite ? snow ?? day : day }
        if let car, let day = car.day, picture == url(of: car.file) { return day }
        return nil
    }

    /// Whether this shows the floor with the front door.
    var isMain: Bool { folder.lastPathComponent.hasPrefix("main") }

    private enum CodingKeys: CodingKey { case angle, size, place, core, relief, level, role, rise, car, day, snow, air, spaces }

    init(folder: URL) throws {
        self = try JSONDecoder().decode(Self.self, from: Data(contentsOf: folder.appending(path: "floor.json")))
        self.folder = folder
    }

    /// What a picture is for, if it isn't for looking into the floor.
    enum Role: String, Decodable, Sendable {
        /// With its top on, for under the floor above.
        case closed
        /// Without walls or furniture, for while they grow.
        case bare
        /// Only what is outdoors, with a hole for the house. It lies around the floor below, which is in the ground.
        case ground
    }

    /// The same picture in the light of the sky, and in that of the sun from the east, the south and the west.
    struct Sunlit: Decodable, Equatable, Sendable {
        let sky: String
        /// Nil where no sun gets.
        let morning, noon, evening: String?
    }

    /// The heights between which a floor grows, in metres above the main floor.
    struct Rise: Decodable, Equatable, Sendable {
        /// A picture of how high everything is, and where walls are cut.
        let file: String
        /// Where the floor below is cut, where this one is, and where it lies.
        let low, high, floor: Double
        /// How far away the camera is, and how steeply it looks down in radians.
        let focal, tilt: Double
        /// Whether the floor below is in the ground, and out of sight from here.
        let buries: Bool

        static let still = Rise(file: "", low: 0, high: 0, floor: 0, focal: 1, tilt: 0, buries: false)
    }

    /// The camera that took the picture, in metres, and a picture of how far away everything is.
    struct Relief: Decodable, Equatable, Sendable {
        let file: String
        let eye, right, up, forward: SIMD3<Float>
        /// How far away the picture's metres are measured.
        let focal: Float
        let near, far: Float

        /// Which way it looks, from the back of the house, and how far up.
        var yaw: Float { atan2(forward.x, forward.y) }
        var pitch: Float { asin(forward.z) }
    }

    /// The car with its cable, to lay over the floor in the dark.
    struct ParkedCar: Decodable, Equatable, Sendable {
        let file: String
        let frame: CGRect
        let day: Sunlit?
        /// What the green light at its plug adds while it charges.
        let charging: Light

        struct Light: Decodable, Equatable, Sendable {
            let file: String
            let frame: CGRect
        }
    }

    /// A room, or a part of the floor that has no lights to control.
    struct Space: Decodable, Equatable, Sendable, Identifiable {
        let name: String
        let outlines: [[CGPoint]]
        /// The middle of the room's name.
        let label: CGPoint
        /// What each of the room's lights adds to the floor's picture.
        let glows: [Glow]?
        let lights: Borrowed?
        /// Where someone stands in the room's own picture, in metres.
        let stand: SIMD2<Float>?

        var id: String { name }

        struct Glow: Decodable, Equatable, Sendable {
            let file: String
            let frame: CGRect
            /// Words in the names of the lights it shows. Without any it shows the ones that no other glow does.
            let words: [String]?
        }

        /// Lights that Home Assistant keeps in a room on another floor.
        struct Borrowed: Decodable, Equatable, Sendable {
            let room: String
            let words: [String]
        }
    }
}

extension FloorScene {
    /// The picture that knows the most of this floor's rooms, so the floors can have any name.
    static func showing(_ floor: Floor, from angle: HouseAngle = .dollhouse) -> FloorScene? {
        knowing(floor) { $0.angle == angle && $0.role == nil }
    }

    /// Another picture of the same floor.
    static func showing(_ floor: Floor, as role: Role, from angle: HouseAngle = .dollhouse) -> FloorScene? {
        knowing(floor) { $0.angle == angle && $0.role == role }
    }

    private static func knowing(_ floor: Floor, where fits: (FloorScene) -> Bool) -> FloorScene? {
        all
            .filter { fits($0) && $0.shows(anyOf: floor) }
            .map { scene in (scene: scene, known: floor.rooms.count(where: scene.shows)) }
            .max { $0.known < $1.known }?
            .scene
    }

    /// A picture of a room alone, seen from somewhere else, such as the back of the house for the Backyard.
    static func portrait(of room: Room) -> FloorScene? {
        all.first { $0.angle == nil && $0.shows(room) }
    }

    func shows(anyOf floor: Floor) -> Bool { floor.rooms.contains(where: shows) }

    func shows(_ room: Room) -> Bool {
        spaces.contains { $0.isNamed(after: room) }
    }

    /// The rooms in the picture that can be controlled, by the name of their space.
    func rooms(in house: House, on floor: Floor) -> [Space.ID: Room] {
        let found = spaces.compactMap { space in space.room(in: house, on: floor).map { (space.id, $0) } }
        return Dictionary(uniqueKeysWithValues: found)
    }

    /// The light of each glow, by its file.
    func lights(in rooms: [Space.ID: Room]) -> [String: GlowLight] {
        let lights = spaces.flatMap { space in (space.glows ?? []).map { ($0.file, space.light(of: $0, in: rooms[space.id])) } }
        return Dictionary(lights) { $0.level > $1.level ? $0 : $1 }
    }

    /// Every room in the picture, also the ones with nothing to control.
    func places(in house: House, on floor: Floor) -> [Space.ID: Room] {
        Dictionary(uniqueKeysWithValues: spaces.map { ($0.id, $0.room(in: house, on: floor) ?? Room(named: $0.name)) })
    }

    /// Rooms in the picture whose lights belong to another floor in Home Assistant.
    func borrowedRooms(in house: House, on floor: Floor) -> [Room] {
        spaces.filter { space in !floor.rooms.contains(where: space.isNamed) }.compactMap { $0.room(in: house, on: floor) }
    }
}

extension FloorScene {
    /// The frame that every floor seen from this angle fits in, in metres.
    var house: CGRect {
        guard let core = centered(core ?? place) else { return CGRect(origin: .zero, size: size) }
        return Self.all.filter { $0.angle == angle }.compactMap { $0.centered($0.core ?? $0.place) }.reduce(core) { $0.union($1) }
    }

    private func centered(_ part: CGRect?) -> CGRect? { part?.offsetBy(dx: 0, dy: level ?? 0) }

    /// Where this floor goes when the whole house gets a size on screen.
    func frame(in house: CGRect, of size: CGSize) -> CGRect {
        (centered(place) ?? house)
            .offsetBy(dx: -house.minX, dy: -house.minY)
            .applying(CGAffineTransform(scaleX: size.width / house.width, y: size.height / house.height))
    }
}

extension FloorScene.Space {
    /// How much of a glow to show. An eye sees a lamp at a tenth of its power as nearly half as bright, and a room with any
    /// light on has to stand out from the dark ones.
    func level(of glow: Glow, in room: Room?) -> Double {
        guard let room else { return 0 }
        let shown = Room(id: room.id, name: room.name, lights: lights(of: glow, in: room), scenes: [])
        return shown.isLit ? pow(max(shown.brightness, 0.02), 0.35) : 0
    }

    /// The same with the color of its lights.
    func light(of glow: Glow, in room: Room?) -> GlowLight {
        GlowLight(level: level(of: glow, in: room), tint: room.map { lights(of: glow, in: $0).tint } ?? .one)
    }

    /// The lights of the room that one of its glows shows.
    private func lights(of glow: Glow, in room: Room) -> [Light] {
        let claimed = (glows ?? []).compactMap(\.words).joined()
        return room.lights.filter { light in
            let matches = { (word: String) in light.name.localizedCaseInsensitiveContains(word) }
            return glow.words?.contains(where: matches) ?? !claimed.contains(where: matches)
        }
    }

    /// The room this space shows. Without one of its own it can stand for some lights of another room.
    func room(in house: House, on floor: Floor) -> Room? {
        if let room = floor.rooms.first(where: isNamed) { return room }
        guard let lights, let owner = house.rooms.first(where: { $0.name == lights.room }) else { return nil }
        let borrowed = owner.lights.filter { light in
            lights.words.contains { light.name.localizedCaseInsensitiveContains($0) }
        }
        return borrowed.isEmpty ? nil : Room(id: owner.id, name: name, lights: borrowed, scenes: [])
    }

    func isNamed(after room: Room) -> Bool {
        name.replacing("’", with: "'").lowercased() == room.name.replacing("’", with: "'").lowercased()
    }
}
