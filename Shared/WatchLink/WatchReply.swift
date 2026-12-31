import Foundation

/// What the iPhone answers.
enum WatchReply: Codable, Equatable, Sendable {
    case house(House)
    /// A picture file, made small enough to send.
    case picture(Data)
    case mediaSettings(MediaSettings)
    /// The house couldn't be reached, or couldn't do what was asked.
    case failed
    case tokenRefused
}
