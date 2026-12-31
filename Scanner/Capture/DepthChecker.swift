import ARKit
import Observation

/// Looks at the depth sensor for a moment before a scan, showing what the camera sees.
@MainActor
@Observable
final class DepthChecker {
    private(set) var preview: CGImage?

    /// Takes about three seconds. Gives up sooner if the person leaves.
    func check() async -> DepthCheck {
        let session = ARSession()
        let configuration = ARWorldTrackingConfiguration()
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
            configuration.frameSemantics = .sceneDepth
        }
        session.run(configuration)
        defer {
            session.pause()
            preview = nil
        }
        let images = CIContext()
        var check = DepthCheck()
        for step in 0..<30 {
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return check }
            guard let frame = session.currentFrame else { continue }
            preview = frame.smallPicture(images)
            // The sensor needs a moment to settle.
            if step >= 10, let confidence = frame.sceneDepth?.confidenceMap {
                check.add(confidence.rows(bytesPerPixel: 1))
            }
        }
        return check
    }
}

private extension ARFrame {
    /// The camera picture at a third of its size, as the sensor sees it.
    func smallPicture(_ images: CIContext) -> CGImage? {
        let picture = CIImage(cvPixelBuffer: capturedImage).transformed(by: CGAffineTransform(scaleX: 1 / 3, y: 1 / 3))
        return images.createCGImage(picture, from: picture.extent)
    }
}
