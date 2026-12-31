/// How much of a camera the recorder keeps. It is one choice for the whole house.
enum RecordingMode: String, Codable, CaseIterable, Sendable {
    /// Nothing. What was recorded before stays as long as it would have.
    case live
    case picture
    /// The picture and the sound.
    case sound
}
