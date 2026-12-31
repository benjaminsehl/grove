/// What sort of thing it is, which decides the pictures it needs.
nonisolated enum ThingKind: String, Codable, CaseIterable, Sendable {
    case walls, floor, ceiling, window, door, lamp, furniture, rug, fabric, art, other

    var name: String {
        switch self {
        case .walls: "Walls"
        case .floor: "Floor"
        case .ceiling: "Ceiling"
        case .window: "Window"
        case .door: "Door"
        case .lamp: "Lamp"
        case .furniture: "Furniture"
        case .rug: "Rug"
        case .fabric: "Fabric"
        case .art: "Art"
        case .other: "Something else"
        }
    }

    var symbol: String {
        switch self {
        case .walls: "square.split.bottomrightquarter"
        case .floor: "square.grid.3x3"
        case .ceiling: "rectangle.tophalf.inset.filled"
        case .window: "window.vertical.closed"
        case .door: "door.left.hand.closed"
        case .lamp: "lamp.table"
        case .furniture: "sofa"
        case .rug: "rectangle.pattern.checkered"
        case .fabric: "scissors"
        case .art: "photo.artframe"
        case .other: "shippingbox"
        }
    }

    var shots: [Shot] {
        switch self {
        case .walls:
            [
                Shot("Straight on", "One whole wall, with the phone level and square to it."),
                Shot("Close-up in daylight", "A hand’s width of the paint or paper, lamps off."),
                Shot("Trim", "The baseboard, crown and door trim, close."),
            ]
        case .floor:
            [
                Shot("Straight down", "Hold the phone flat above the boards or tiles."),
                Shot("Close-up", "The grain or grout, close enough to see its texture."),
                Shot("Across the light", "Low, toward a window, so the shine shows."),
            ]
        case .ceiling:
            [Shot("From below", "Straight up, with the lights and any trim.")]
        case .window:
            [
                Shot("Straight on", "The whole window with its trim, phone level."),
                Shot("Frame close-up", "The frame, latch and sill."),
                Shot("The view out", "Up against the glass, exposed for outside. Tap the garden to set it."),
            ]
        case .door:
            [
                Shot("Straight on", "The whole door with its trim, phone level."),
                Shot("Handle", "The handle and hinges, close."),
            ]
        case .lamp:
            [
                Shot("Whole lamp, off", "All of it, level with the middle."),
                Shot("Shade close-up", "The shade’s material and edge."),
                Shot("Base close-up", "The base or canopy."),
                Shot("Switched on", "The same as the first, lit, with other lights off."),
            ]
        case .furniture:
            [
                Shot("Front", "All of it, level with its middle."),
                Shot("Left side", "Your left as you face it."),
                Shot("Right side", "Your right as you face it."),
                Shot("Back", "Pull it away from the wall if you can."),
                Shot("Material close-up", "Fabric, wood or metal, close enough to see its texture."),
            ]
        case .rug:
            [
                Shot("Straight down", "All of it, or a quarter at a time, with the phone flat."),
                Shot("Edge", "The border and fringe."),
                Shot("Pile close-up", "Close enough to see the threads."),
            ]
        case .fabric:
            [
                Shot("As it hangs", "All of it, level, as it usually sits."),
                Shot("Flat, straight on", "Smooth it flat and fill the picture."),
                Shot("Weave close-up", "Close enough to see the threads."),
            ]
        case .art:
            [
                Shot("Straight on", "Square to it, with the frame. Step aside if you see a reflection."),
                Shot("Frame close-up", "One corner of the frame."),
            ]
        case .other:
            [
                Shot("Whole thing", "All of it, level with its middle."),
                Shot("Close-up", "What it’s made of."),
            ]
        }
    }

    /// Whether every side matters, so walking around it is worth it.
    var suitsWalkAround: Bool { self == .furniture || self == .lamp || self == .other }
}
