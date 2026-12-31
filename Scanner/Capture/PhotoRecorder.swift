import ARKit
import CoreMotion
import Observation
import OSLog

/// Takes photos by itself while a scan runs.
@MainActor
@Observable
final class PhotoRecorder {
    private(set) var count = 0
    private(set) var depth = DepthQuality()
    private(set) var sides = SideCoverage()
    /// The newest photo's size in millions of pixels.
    private(set) var megapixels: Int?
    /// The phone is moving too fast for sharp photos.
    private(set) var isRushed = false
    /// The phone can't tell where it is, so it isn't taking photos.
    var isLost: Bool { missesInARow >= 20 }
    private var missesInARow = 0
    private var wantsCloseUp = false
    private var task: Task<Void, Never>?
    private let motion = CMMotionManager()

    func start(_ session: ARSession, savingTo folder: URL) throws {
        let writer = try PhotoWriter(folder: folder)
        count = 0
        depth = DepthQuality()
        sides = SideCoverage()
        megapixels = nil
        isRushed = false
        missesInARow = 0
        wantsCloseUp = false
        motion.startDeviceMotionUpdates(using: .xMagneticNorthZVertical)
        task = Task {
            var filter = PhotoFilter()
            while !Task.isCancelled {
                if let frame = session.currentFrame, case .normal = frame.camera.trackingState {
                    missesInARow = 0
                    let camera = frame.camera
                    let isDue = filter.keeps(camera.transform, at: frame.timestamp, exposure: camera.exposureDuration)
                    if isRushed != filter.isRushed { isRushed = filter.isRushed }
                    if wantsCloseUp || isDue { await takePhoto(session, instead: frame, with: writer) }
                } else {
                    missesInARow += 1
                }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    /// Stops, and waits for the last photo to be saved.
    func stop() async {
        task?.cancel()
        await task?.value
        task = nil
        motion.stopDeviceMotionUpdates()
    }

    /// Takes a photo at the next chance, for a fabric or a label.
    func takeCloseUp() {
        wantsCloseUp = true
    }

    /// Takes a photo at the camera's full resolution. Saves the video frame if that fails, or if only the video frame
    /// has distances.
    private func takePhoto(_ session: ARSession, instead frame: ARFrame, with writer: PhotoWriter) async {
        let kind = wantsCloseUp ? PhotoKind.stills : .frames
        wantsCloseUp = false
        do {
            let photo = try await session.captureHighResolutionFrame()
            if photo.anyDepth == nil, frame.anyDepth != nil { await save(frame, as: .frames, with: writer) }
            await save(photo, as: kind, with: writer)
        } catch {
            Logger.scanner.error("Full-resolution photo not taken: \(error)")
            await save(frame, as: kind, with: writer)
        }
    }

    private func save(_ frame: ARFrame, as kind: PhotoKind, with writer: PhotoWriter) async {
        do {
            let settings = PhotoSettings(motion: motion.deviceMotion)
            let saved = try await writer.write(frame, kind: kind, settings: settings)
            count = saved.count
            sides.add(frame.camera.transform)
            let pixels = CVPixelBufferGetWidth(frame.capturedImage) * CVPixelBufferGetHeight(frame.capturedImage)
            megapixels = Int((Double(pixels) / 1_000_000).rounded())
            if kind == .frames { depth.add(saved.confidence) }
        } catch {
            Logger.scanner.error("Photo not saved: \(error)")
        }
    }
}

nonisolated extension Logger {
    static let scanner = Logger(subsystem: "Grove", category: "scan")
}
