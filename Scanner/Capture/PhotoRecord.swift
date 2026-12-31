import ARKit

/// One line of `cameras.jsonl`: where the camera was for one photo, and how it was set.
nonisolated struct PhotoRecord: Codable {
    let image: String
    /// The photo's own size, which is larger for full-resolution photos than for the camera's video.
    let imageSize: [Int]
    /// Distances from the camera in metres, as rows of 32-bit floats covering the same view as the photo.
    var depth: String?
    /// How sure the phone is of each distance, one byte each: 0 low, 1 medium, 2 high.
    var confidence: String?
    var depthSize: [Int]?
    /// Camera to world, as four rows. Metres, Y up, the camera looking along its own -Z.
    let transform: [[Float]]
    /// The 3 by 3 camera matrix for the photo, as three rows, in pixels.
    let intrinsics: [[Float]]
    let time: Double
    let exposureSeconds: Double
    let exposureOffset: Float
    let iso: Double?
    /// Red, green and blue gains.
    let whiteBalance: [Float]?
    /// The phone's attitude as x, y, z, w, in a frame with X to magnetic north and Z up.
    let compass: [Double]?

    init(_ frame: ARFrame, image: String, settings: PhotoSettings) {
        self.image = image
        let size = CGSize(
            width: CVPixelBufferGetWidth(frame.capturedImage), height: CVPixelBufferGetHeight(frame.capturedImage)
        )
        imageSize = [Int(size.width), Int(size.height)]
        let pose = frame.camera.transform.transpose
        transform = [pose.columns.0, pose.columns.1, pose.columns.2, pose.columns.3].map { [$0.x, $0.y, $0.z, $0.w] }
        let lens = Self.lens(frame.camera.intrinsics, from: frame.camera.imageResolution, to: size).transpose
        intrinsics = [lens.columns.0, lens.columns.1, lens.columns.2].map { [$0.x, $0.y, $0.z] }
        time = frame.timestamp
        exposureSeconds = frame.camera.exposureDuration
        exposureOffset = frame.camera.exposureOffset
        iso = (frame.exifData[kCGImagePropertyExifISOSpeedRatings as String] as? [NSNumber])?.first?.doubleValue
        whiteBalance = settings.whiteBalance
        compass = settings.compass
    }

    /// The camera matrix for a photo of another size than the one ARKit gave it for.
    static func lens(_ lens: simd_float3x3, from size: CGSize, to newSize: CGSize) -> simd_float3x3 {
        let scale = SIMD3(Float(newSize.width / size.width), Float(newSize.height / size.height), 1)
        return simd_float3x3(diagonal: scale) * lens
    }
}
