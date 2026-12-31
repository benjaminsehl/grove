import ARKit
import CoreImage
import ImageIO

/// Saves photos, their LiDAR distances and their camera positions, away from the main thread.
actor PhotoWriter {
    private let folder: URL
    private let cameras: FileHandle
    private let images = CIContext()
    private var count = 0

    init(folder: URL) throws {
        self.folder = folder
        for kind in PhotoKind.allCases {
            try FileManager.default.createDirectory(
                at: folder.appending(path: kind.rawValue), withIntermediateDirectories: true
            )
        }
        let list = folder.appending(path: "cameras.jsonl")
        try Data().write(to: list)
        cameras = try FileHandle(forWritingTo: list)
    }

    /// Saves one frame. Returns how many are saved so far, and how sure the phone is of this one's distances.
    func write(_ frame: ARFrame, kind: PhotoKind, settings: PhotoSettings) throws -> (count: Int, confidence: Data) {
        let name = kind.rawValue + "/" + String(format: "%05d", count + 1)
        var record = PhotoRecord(frame, image: name + ".jpg", settings: settings)
        guard let sRGB = CGColorSpace(name: CGColorSpace.sRGB) else { throw CocoaError(.featureUnsupported) }
        try images.writeJPEGRepresentation(
            of: CIImage(cvPixelBuffer: frame.capturedImage),
            to: folder.appending(path: record.image),
            colorSpace: sRGB,
            options: [CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): 0.9]
        )
        var sureness = Data()
        if let depth = frame.anyDepth {
            record.depth = name + ".depth"
            record.depthSize = [CVPixelBufferGetWidth(depth.depthMap), CVPixelBufferGetHeight(depth.depthMap)]
            try depth.depthMap.rows(bytesPerPixel: 4).write(to: folder.appending(path: name + ".depth"))
            if let confidence = depth.confidenceMap {
                record.confidence = name + ".confidence"
                sureness = confidence.rows(bytesPerPixel: 1)
                try sureness.write(to: folder.appending(path: name + ".confidence"))
            }
        }
        // The line goes last, so every photo it names is already saved.
        try cameras.write(contentsOf: ScanJSON.encode(record) + Data("\n".utf8))
        count += 1
        return (count, sureness)
    }
}

nonisolated extension ARFrame {
    var anyDepth: ARDepthData? { sceneDepth ?? smoothedSceneDepth }
}
