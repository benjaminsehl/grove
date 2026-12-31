/// The pictures of a floor, each with the rooms in it. Finding them compares the names of all rooms, which is too slow to
/// do again for every step of a moving finger.
struct FloorScenes {
    let floor: Floor
    let open, closed, bare: Match?
    /// What lies around the floor below.
    let ground: Match?

    struct Match {
        let scene: FloorScene
        let rooms: [FloorScene.Space.ID: Room]
        /// The light of each of its glows, by file.
        let glows: [String: GlowLight]
    }

    /// Everything it takes to grow this floor, or to grow another one on it.
    var matches: [Match] { [open, closed, bare, ground].compactMap(\.self) }

    init(_ floor: Floor, of house: House, from angle: HouseAngle) {
        func match(_ scene: FloorScene?) -> Match? {
            scene.map { scene in
                let rooms = scene.rooms(in: house, on: floor)
                return Match(scene: scene, rooms: rooms, glows: scene.lights(in: rooms))
            }
        }
        self.floor = floor
        self.open = match(FloorScene.showing(floor, from: angle))
        self.closed = match(FloorScene.showing(floor, as: .closed, from: angle))
        self.bare = match(FloorScene.showing(floor, as: .bare, from: angle))
        self.ground = match(FloorScene.showing(floor, as: .ground, from: angle))
    }
}
