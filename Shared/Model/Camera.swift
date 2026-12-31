/// A security camera. Its pictures come separately, when someone looks.
struct Camera: Codable, Identifiable, Equatable, Sendable {
    /// Also where its pictures come from.
    let id: String
    let name: String
    var isReachable = true
    /// Where its video comes from, which some cameras have apart from their pictures. Without it, there is only one
    /// picture after another.
    var video: String?
    /// Where to get its video when that doesn't work, if there is another way.
    var otherVideo: String?
    var room: Room.ID?

    /// Every way to its video, best first.
    var videos: [String] { [video, otherVideo].compactMap(\.self) }
}
