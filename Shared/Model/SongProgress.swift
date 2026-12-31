import Foundation

/// How far into a song a player was, and when it said so. Home Assistant doesn't report every second that passes.
struct SongProgress: Codable, Equatable, Sendable {
    /// Both in seconds.
    let duration: Double
    let position: Double
    let reported: Date

    func elapsed(at now: Date, isPlaying: Bool) -> Double {
        let sinceReport = isPlaying ? max(0, now.timeIntervalSince(reported)) : 0
        return min(max(0, position + sinceReport), duration)
    }
}
