/// Where a scan is up to.
enum ScanPhase: Equatable {
    /// Checking the depth sensor and waiting for the camera.
    case preparing
    case scanning
    case saving
    case saved
    case failed(String)
}
