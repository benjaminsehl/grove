import Foundation

/// How much of a room is captured.
struct RoomSummary: Identifiable, Equatable {
    let place: Place
    let progress: Double
    let missingShots: Int
    /// Finished scans of the whole room.
    let scans: Int

    var id: Place { place }

    init(_ place: Place, library: ScanLibrary, scans: [Scan]) {
        self.place = place
        let details = RoomFile.details(of: place, in: library)
        progress = details.progress
        missingShots = details.missingShots
        self.scans = scans.count { $0.place == place && $0.finishedAt != nil }
    }

    var status: String {
        let photos = missingShots == 0 ? "All photos taken" : "\(missingShots) photos to take"
        return scans == 0 ? photos : "Scanned, \(photos.lowercased())"
    }
}
