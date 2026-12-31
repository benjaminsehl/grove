import simd

/// An open doorway in a room's picture.
struct Doorway: Decodable, Sendable {
    /// The room beyond it.
    let to: String
    /// The yaw and pitch of each corner, in order around it.
    let corners: [SIMD2<Float>]
    let lights: [Lamp]?
    /// How much the light of the room beyond brightens the whole picture, if that is known.
    let mean: Float?

    /// A light in the room beyond, and how much it brightens the picture, if that is known.
    struct Lamp: Decodable, Sendable, LampSource {
        let room: String?
        let words: [String]?
        let mean: Float?
    }

    /// The direction through its middle.
    var middle: SIMD3<Float> { normalize(corners.map(Self.direction).reduce(.zero, +)) }

    /// A plane through the eye along each side, facing inward. A direction in front of all of them goes through the doorway.
    var sides: [SIMD3<Float>] {
        let corners = corners.map(Self.direction), middle = middle
        return corners.indices.map { place in
            let side = normalize(cross(corners[place], corners[(place + 1) % corners.count]))
            return dot(side, middle) < 0 ? -side : side
        }
    }

    private static func direction(_ corner: SIMD2<Float>) -> SIMD3<Float> {
        RoomCamera(yaw: corner.x, pitch: corner.y).forward
    }
}

extension RoomPicture.Scene {
    /// The shader has room for eight doorways, with four sides each.
    var doorwaysFit: Bool { (doors ?? []).count <= 8 && (doors ?? []).allSatisfy { $0.corners.count == 4 } }

    /// One doorway to each room that has a picture to go to.
    var ways: [Doorway] {
        (doors ?? []).reduce(into: []) { found, door in
            let isNew = !found.contains { $0.to == door.to }
            if isNew, RoomPicture.folder(named: door.to) != nil { found.append(door) }
        }
    }

    /// The doorway a finger points at. A narrow one can be missed by up to a finger.
    func doorway(toward direction: SIMD3<Float>, finger: Float) -> Doorway? {
        let near = (doors ?? []).map { door in
            (door: door, depth: door.sides.map { dot($0, direction) }.min() ?? -1)
        }
        return near.filter { $0.depth > -sin(finger) }.max { $0.depth < $1.depth }?.door
    }

    /// The doorways whose rooms add light to the picture.
    var litDoorways: [Doorway] { next == nil ? [] : (doors ?? []).filter { $0.lights?.isEmpty == false } }

    /// The light in the room beyond each of the `litDoorways`, from 0 to 1.
    func levelsBeyond(in house: House) -> [Float] {
        litDoorways.map { door in
            let lamps = door.lights ?? [], whole = lamps.map { $0.mean ?? 1 }.reduce(0, +)
            guard whole > 0 else { return 0 }
            return lamps.map { lamp in
                (lamp.mean ?? 1) * Self.brightness(of: Self.realLights(in: lamp.room, of: house).filter { lamp.matches($0) })
            }.reduce(0, +) / whole
        }
    }

    /// The colour of the light in the room beyond each of the `litDoorways`.
    func tintsBeyond(in house: House) -> [SIMD3<Float>] {
        litDoorways.map { door in
            (door.lights ?? []).flatMap { lamp in Self.realLights(in: lamp.room, of: house).filter { lamp.matches($0) } }.tint
        }
    }

    /// The light to draw beyond each of the `litDoorways`. A bright room seen from a dark one is held back,
    /// as an eye does, so it doesn't wash out.
    func strengthsBeyond(for beyond: [Float], in levels: [Float]) -> [Float] {
        zip(litDoorways, beyond).map { door, level in
            let light = 10 * (door.mean ?? 0) * level, here = brightness(for: levels)
            return light > here ? level * pow(here / light, 0.56) : level
        }
    }

    /// Where to look on arriving from another room, facing the way one walked.
    func arrival(heading: Float?) -> Float {
        guard let heading, let north else { return yaw }
        return heading + north
    }

    /// Which way someone walks through a doorway, measured from the back of the house.
    func heading(through door: Doorway) -> Float? {
        north.map { atan2(door.middle.x, door.middle.y) - $0 }
    }
}
