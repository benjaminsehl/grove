import AVFoundation
import OSLog

/// The back camera at its full resolution, for photos of one thing at a time.
actor DetailCamera {
    /// Only this actor changes the session. The screen only hands it to the layer that draws it.
    nonisolated(unsafe) let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private var camera: AVCaptureDevice?
    private var rotation: AVCaptureDevice.RotationCoordinator?
    private var capture: PhotoCapture?

    /// Turns the camera on. Returns how far it can zoom, as the Camera app counts it, or nil when there is no camera.
    func start() -> ClosedRange<Double>? {
        if camera == nil { connect() }
        guard let camera else { return nil }
        session.startRunning()
        zoom(to: 1)
        let scale = camera.displayVideoZoomFactorMultiplier
        return camera.minAvailableVideoZoomFactor * scale...min(camera.maxAvailableVideoZoomFactor * scale, 10)
    }

    func stop() {
        session.stopRunning()
    }

    func zoom(to factor: Double) {
        change { camera in
            let wanted = factor / camera.displayVideoZoomFactorMultiplier
            camera.videoZoomFactor = min(max(wanted, camera.minAvailableVideoZoomFactor), camera.maxAvailableVideoZoomFactor)
        }
    }

    /// Focuses and sets the exposure for one place in the picture, from 0 to 1 across the sensor.
    func focus(at point: CGPoint) {
        change { camera in
            if camera.isFocusPointOfInterestSupported {
                camera.focusPointOfInterest = point
                camera.focusMode = .continuousAutoFocus
            }
            if camera.isExposurePointOfInterestSupported {
                camera.exposurePointOfInterest = point
                camera.exposureMode = .continuousAutoExposure
            }
        }
    }

    func turnLight(on: Bool) {
        change { camera in
            if camera.hasTorch, camera.isTorchAvailable { camera.torchMode = on ? .on : .off }
        }
    }

    func takePhoto() async throws -> Data {
        guard let camera, session.isRunning, capture == nil else { throw CocoaError(.featureUnsupported) }
        let settings = AVCapturePhotoSettings()
        settings.maxPhotoDimensions = output.maxPhotoDimensions
        settings.photoQualityPrioritization = .quality
        if let angle = rotation?.videoRotationAngleForHorizonLevelCapture, let connection = output.connection(with: .video),
            connection.isVideoRotationAngleSupported(angle) {
            connection.videoRotationAngle = angle
        }
        Logger.scanner.info("Photo at zoom \(camera.videoZoomFactor), up to \(settings.maxPhotoDimensions.width) wide")
        defer { capture = nil }
        return try await withCheckedThrowingContinuation { continuation in
            let capture = PhotoCapture(continuation)
            self.capture = capture
            output.capturePhoto(with: settings, delegate: capture)
        }
    }

    private func connect() {
        let lenses: [AVCaptureDevice.DeviceType] = [.builtInTripleCamera, .builtInDualWideCamera, .builtInWideAngleCamera]
        let found = AVCaptureDevice.DiscoverySession(deviceTypes: lenses, mediaType: .video, position: .back).devices.first
        guard let found, let input = try? AVCaptureDeviceInput(device: found) else { return }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .photo
        guard session.canAddInput(input), session.canAddOutput(output) else { return }
        session.addInput(input)
        session.addOutput(output)
        output.maxPhotoQualityPrioritization = .quality
        // The 24-megapixel size only comes later, through the photo library, so the choice is the largest or 12.
        if let largest = found.activeFormat.supportedMaxPhotoDimensions.max(by: { $0.width < $1.width }) {
            output.maxPhotoDimensions = largest
        }
        rotation = AVCaptureDevice.RotationCoordinator(device: found, previewLayer: nil)
        camera = found
    }

    private func change(_ change: (AVCaptureDevice) -> Void) {
        guard let camera else { return }
        do {
            try camera.lockForConfiguration()
            defer { camera.unlockForConfiguration() }
            change(camera)
        } catch {
            Logger.scanner.error("Camera setting not changed: \(error)")
        }
    }
}
