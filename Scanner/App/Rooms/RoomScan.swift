/// The two ways to capture a whole room.
enum RoomScan: Identifiable {
    /// Full-resolution photos with camera positions.
    case photos
    /// Walls, doors and windows from RoomPlan.
    case walls

    var id: Self { self }
}
