import AVFoundation
import UIKit

/// The camera's picture, drawn by the system.
final class PreviewView: UIView {
    var onTap: ((CGPoint) -> Void)?
    var preview: AVCaptureVideoPreviewLayer? { layer as? AVCaptureVideoPreviewLayer }

    override static var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    override init(frame: CGRect) {
        super.init(frame: frame)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap)))
    }

    /// Keeps the picture upright on an iPad held sideways.
    override func layoutSubviews() {
        super.layoutSubviews()
        let angle: CGFloat = switch window?.windowScene?.effectiveGeometry.interfaceOrientation {
        case .landscapeRight: 0
        case .landscapeLeft: 180
        case .portraitUpsideDown: 270
        default: 90
        }
        if let connection = preview?.connection, connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Not made from a storyboard")
    }

    @objc private func tap(_ gesture: UITapGestureRecognizer) {
        guard let preview else { return }
        onTap?(preview.captureDevicePointConverted(fromLayerPoint: gesture.location(in: self)))
    }
}
