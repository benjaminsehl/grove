import ARKit
import OSLog

/// The phone's light, for dark places like the attic.
enum CameraLight {
    /// Returns whether the light is on afterwards.
    static func turn(on: Bool) -> Bool {
        guard let camera = ARWorldTrackingConfiguration.configurableCaptureDeviceForPrimaryCamera,
            camera.hasTorch, camera.isTorchAvailable
        else { return false }
        do {
            try camera.lockForConfiguration()
            defer { camera.unlockForConfiguration() }
            camera.torchMode = on ? .on : .off
            return on
        } catch {
            Logger.scanner.error("Light not changed: \(error)")
            return camera.torchMode == .on
        }
    }
}
