import simd

/// Finds the lamp under a finger, and the real lights it stands for.
extension RoomPicture.Scene {
    /// The layer of the lamp nearest to where a finger points. A small lamp counts as at least a finger wide.
    func lamp(toward direction: SIMD3<Float>, finger: Float) -> Int? {
        let near = lights.indices.flatMap { layer in
            (lights[layer].spots ?? []).map { spot in
                let camera = RoomCamera(yaw: spot.x, pitch: spot.y)
                let angle = acos(min(max(dot(camera.forward, direction), -1), 1))
                return (layer: layer, distance: angle / max(spot.z, finger))
            }
        }
        return near.filter { $0.distance <= 1 }.min { $0.distance < $1.distance }?.layer
    }

    /// The real lights behind a layer, as a room of their own. Nil when the house doesn't have them.
    func lamp(_ layer: Int, in house: House) -> Room? {
        let lamp = lights[layer]
        let real = Self.realLights(in: lamp.room, of: house).filter { lamp.matches($0) }
        guard let first = real.first else { return nil }
        let name = real.count == 1 ? first.name : lamp.name ?? first.name
        return Room(id: real.map(\.id).joined(separator: " "), name: name, lights: real, scenes: [])
    }

    /// Every lamp that can be controlled, once each.
    func lamps(in house: House) -> [Room] {
        lights.indices.compactMap { lamp($0, in: house) }.reduce(into: []) { found, lamp in
            if !found.contains(where: { $0.id == lamp.id }) { found.append(lamp) }
        }
    }
}
