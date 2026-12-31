import Foundation

/// Where to play a stretch of recorded video from, and what its player has to send along.
struct RecordedVideo: Equatable, Sendable {
    let url: URL
    var headers: [String: String] = [:]
}
