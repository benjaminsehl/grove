import ARKit
import CoreMotion

/// What the camera and compass said when a photo was taken, which the photo itself doesn't carry.
nonisolated struct PhotoSettings {
    let whiteBalance: [Float]?
    let compass: [Double]?

    init(motion: CMDeviceMotion?) {
        let gains = ARWorldTrackingConfiguration.configurableCaptureDeviceForPrimaryCamera?.deviceWhiteBalanceGains
        whiteBalance = gains.map { [$0.redGain, $0.greenGain, $0.blueGain] }
        compass = motion.map(\.attitude.quaternion).map { [$0.x, $0.y, $0.z, $0.w] }
    }
}
