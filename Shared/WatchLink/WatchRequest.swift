import Foundation

/// What the Watch asks of the iPhone.
enum WatchRequest: Codable, Equatable, Sendable {
    case house
    case perform(HouseCommand)
    /// What a camera sees now.
    case picture(Camera.ID)
    /// The cover of a song or playlist.
    case artwork(URL)
    case mediaSettings
}
