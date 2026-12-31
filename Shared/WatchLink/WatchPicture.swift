import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Makes pictures small enough for a message to the Watch.
enum WatchPicture {
    /// How many bytes a picture may have. A message can have about 64 KB, and packing makes a picture a little larger.
    static let limit = 45_000

    /// A copy no longer than `side` pixels. Nil when it isn't a picture.
    static func shrink(_ data: Data, to side: Int) -> Data? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: side,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let picture = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }
        return [0.6, 0.4, 0.2].lazy.compactMap { file(of: picture, quality: $0) }.first { $0.count <= limit }
    }

    private static func file(of picture: CGImage, quality: Double) -> Data? {
        let data = NSMutableData()
        guard let file = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(file, picture, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        return CGImageDestinationFinalize(file) ? data as Data : nil
    }
}
