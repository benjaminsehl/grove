import Foundation

/// How sure the phone is of its distances with a plain camera session, before RoomPlan takes over. If this is good and
/// the scan's own distances are poor, RoomPlan's session is to blame rather than the sensor.
nonisolated struct DepthCheck: Codable, Equatable {
    private(set) var pictures = 0
    /// The share of distances with high confidence, from 0 to 1, averaged over the pictures.
    private(set) var high = 0.0
    private(set) var medium = 0.0

    /// Call this for each picture, with its confidence in each distance: 0 low, 1 medium, 2 high.
    mutating func add(_ confidence: Data) {
        guard !confidence.isEmpty else { return }
        pictures += 1
        high += (Self.share(of: 2, in: confidence) - high) / Double(pictures)
        medium += (Self.share(of: 1, in: confidence) - medium) / Double(pictures)
    }

    private static func share(of level: UInt8, in confidence: Data) -> Double {
        Double(confidence.count { $0 == level }) / Double(confidence.count)
    }
}
