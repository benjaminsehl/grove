import CoreGraphics

/// A room someone opens from the picture of its floor.
struct RoomEntrance {
    let page: HomePage
    let space: FloorScene.Space
    let scene: FloorScene
    /// The rooms of the floor as they are lit now.
    let rooms: [FloorScene.Space.ID: Room]
    let car: Car?
    /// Where the picture is on the screen.
    let frame: CGRect

    /// Whether the room has a picture of its own to arrive in.
    var hasPicture: Bool { RoomPicture.folder(named: space.name) != nil }
}
