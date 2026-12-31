extension HouseGlance {
    var lights: String {
        switch litRooms {
        case 0: "All dark"
        case 1: "1 room lit"
        default: "\(litRooms) rooms lit"
        }
    }

    /// The rooms lit, and the temperature when it is known.
    var lightsAndInside: String { inside.map { "\(lights), \($0.degrees) inside" } ?? lights }
}
