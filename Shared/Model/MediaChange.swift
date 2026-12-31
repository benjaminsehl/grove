/// One thing a media player can be asked to change.
enum MediaChange: Codable, Equatable, Sendable {
    case playing(Bool)
    case power(Bool)
    case volume(Double)
    case leader(MediaPlayer.ID)
    case source(String)
}
