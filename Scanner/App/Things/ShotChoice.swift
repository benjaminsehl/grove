/// The shot to open the camera with.
struct ShotChoice: Identifiable {
    let shot: Shot
    var id: String { shot.name }
}
