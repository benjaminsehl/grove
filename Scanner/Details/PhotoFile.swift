import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Saves detail photos as JPEGs, which every program reads.
nonisolated enum PhotoFile {
    /// Keeps the full size and the lens details, and leaves out where it was taken. Returns its size the way up it's seen.
    @concurrent
    static func save(_ photo: Data, to file: URL) async throws -> CGSize {
        guard let source = CGImageSourceCreateWithData(photo as CFData, nil), CGImageSourceGetCount(source) > 0,
            let details = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = details[kCGImagePropertyPixelWidth] as? Int,
            let height = details[kCGImagePropertyPixelHeight] as? Int
        else { throw CocoaError(.fileReadCorruptFile) }

        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        guard let copy = CGImageDestinationCreateWithURL(file as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        let changes: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: 0.92, kCGImagePropertyGPSDictionary: kCFNull as Any,
        ]
        CGImageDestinationAddImageFromSource(copy, source, 0, changes as CFDictionary)
        guard CGImageDestinationFinalize(copy) else { throw CocoaError(.fileWriteUnknown) }

        // From 5 up, the orientation turns the picture on its side.
        let isTurned = (details[kCGImagePropertyOrientation] as? Int ?? 1) >= 5
        return isTurned ? CGSize(width: height, height: width) : CGSize(width: width, height: height)
    }

    /// A small copy for the screen.
    @concurrent
    static func thumbnail(of file: URL, longestSide: Int) async -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: longestSide,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
