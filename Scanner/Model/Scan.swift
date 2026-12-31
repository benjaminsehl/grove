import Foundation

/// What `scan.json` says about one scan.
nonisolated struct Scan: Codable, Identifiable, Sendable {
    let id: UUID
    let place: Place
    let startedAt: Date
    var finishedAt: Date?
    var photoCount = 0
    /// Photos at the camera's full resolution, rather than the smaller ones RoomPlan allows. Missing on older scans.
    var isSharp: Bool?
    /// How well the depth sensor worked just before a room scan.
    let depthCheck: DepthCheck?
    /// What went wrong, when the phone stopped the scan early or couldn't build the room.
    var problem: String?
    /// Tells whoever opens the files how to read the numbers in `cameras.jsonl`.
    var axes = "Metres, Y up. Matrices are lists of rows, camera to world. The camera looks along its own -Z."

    init(place: Place, depthCheck: DepthCheck? = nil, startedAt: Date = .now) {
        id = UUID()
        self.place = place
        self.depthCheck = depthCheck
        self.startedAt = startedAt
    }
}
