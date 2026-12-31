import Foundation

/// Turns the state of the house into a brightness for each light in a room's picture.
extension RoomPicture.Scene {
    func levels(of room: String, in house: House, daylight: SIMD3<Float> = .zero) -> [Float] {
        var levels = lights.map { layer in
            Self.brightness(of: Self.realLights(in: layer.room, of: house).filter { layer.matches($0) })
        }
        // A light the picture doesn't know still lights the room, so it never looks dark with a light on.
        if levels.allSatisfy({ $0 == 0 }) {
            let brightness = Self.brightness(of: Self.realLights(in: room, of: house))
            for place in lights.indices where lights[place].room.map(\.fileName) == room.fileName {
                levels[place] = brightness
            }
        }
        if hasDaylight { levels[0] = daylight.max() }
        return levels
    }

    /// The colour of each light, next to its level.
    func tints(of room: String, in house: House, daylight: SIMD3<Float> = .zero) -> [SIMD3<Float>] {
        lights.map { layer in
            guard layer.room != nil else { return daylight.max() > 0 ? daylight / daylight.max() : .one }
            let known = Self.realLights(in: layer.room, of: house).filter { layer.matches($0) && $0.state.isOn }
            return (known.isEmpty ? Self.realLights(in: room, of: house) : known).tint
        }
    }

    static func realLights(in room: String?, of house: House) -> [Light] {
        guard let room = room.map(\.fileName) else { return [] }
        return house.rooms.filter { $0.name.fileName == room }.flatMap(\.lights)
    }

    static func brightness(of lights: [Light]) -> Float {
        guard !lights.isEmpty else { return 0 }
        return lights.map { $0.state.isOn ? Float($0.state.brightness ?? 1) : 0 }.reduce(0, +) / Float(lights.count)
    }
}

/// Something in a picture that follows real lights, found by the words in their names.
protocol LampSource {
    var room: String? { get }
    var words: [String]? { get }
}

extension LampSource {
    func matches(_ light: Light) -> Bool {
        guard let words else { return true }
        let name = light.name.fileName
        return words.contains { name.contains($0.fileName) }
    }
}
