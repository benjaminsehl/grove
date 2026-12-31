import ARKit

/// The distance sensor on Pro iPhones and newer iPad Pros. Scanning is only offered with it.
enum LiDAR {
    static var isAvailable: Bool {
        #if DEBUG
        // Shows the scanning screens in the simulator: launch with `-showScanning YES`.
        if UserDefaults.standard.bool(forKey: "showScanning") { return true }
        #endif
        return ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
    }
}
