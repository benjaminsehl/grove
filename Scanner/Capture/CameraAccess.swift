import AVFoundation

/// Asks to use the camera, the first time a scan needs it.
enum CameraAccess {
    static let refusal = "Grove can’t use the camera. Turn it on in Settings, under Apps, Grove."

    static func isAllowed() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .video)
    }
}
