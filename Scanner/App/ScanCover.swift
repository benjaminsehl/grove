import SwiftUI

/// Scanning, photos, notes and sizes for each room, over the whole screen. Opens at one room, or at the house.
public struct ScanCover: View {
    private let room: ScanRoom?
    private let library = Result { try ScanLibrary.onThisPhone() }

    public init(room: ScanRoom? = nil) {
        self.room = room
    }

    /// Whether this device can scan, and not only take photos and notes.
    public static var canScan: Bool { LiDAR.isAvailable }

    public var body: some View {
        switch library {
        case .success(let library):
            HouseScanView(library: library, room: room).tint(.ember)
        case .failure(let error):
            ContentUnavailableView(
                "Can’t save scans", systemImage: "externaldrive.badge.xmark",
                description: Text(error.localizedDescription)
            )
        }
    }
}
