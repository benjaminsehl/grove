import Foundation

/// Notices when the depth sensor isn't seeing well, so a bad scan shows up while the person can still fix it.
nonisolated struct DepthQuality {
    private var poorInARow = 0

    var isPoor: Bool { poorInARow >= 5 }

    /// Call this for each photo, with the phone's confidence in each distance: 0 low, 1 medium, 2 high.
    mutating func add(_ confidence: Data) {
        guard !confidence.isEmpty else { return }
        let sure = confidence.count { $0 == 2 }
        poorInARow = sure * 10 < confidence.count ? poorInARow + 1 : 0
    }
}
