import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import Scanner

struct PhotoFileTests {
    @Test func `a photo keeps its size and loses its location`() async throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString).appending(path: "rug/edge.jpg")
        let size = try await PhotoFile.save(try photo(width: 40, height: 30, orientation: 6), to: file)
        #expect(size == CGSize(width: 30, height: 40))

        let source = try #require(CGImageSourceCreateWithURL(file as CFURL, nil))
        let details = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(CGImageSourceGetType(source) as String? == UTType.jpeg.identifier)
        #expect(details[kCGImagePropertyPixelWidth] as? Int == 40)
        #expect(details[kCGImagePropertyOrientation] as? Int == 6)
        #expect(details[kCGImagePropertyGPSDictionary] == nil)
    }

    @Test func `something that isn't a photo is refused`() async {
        await #expect(throws: CocoaError.self) {
            try await PhotoFile.save(Data("no".utf8), to: .temporaryDirectory.appending(path: "no.jpg"))
        }
    }

    private func photo(width: Int, height: Int, orientation: Int) throws -> Data {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        let data = NSMutableData()
        let file = try #require(CGImageDestinationCreateWithData(data, UTType.heic.identifier as CFString, 1, nil)
            ?? CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        let details: [CFString: Any] = [
            kCGImagePropertyOrientation: orientation,
            kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 45.0, kCGImagePropertyGPSLatitudeRef: "N"],
        ]
        CGImageDestinationAddImage(file, try #require(context.makeImage()), details as CFDictionary)
        #expect(CGImageDestinationFinalize(file))
        return data as Data
    }
}
