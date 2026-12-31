import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

/// The colors a cover gives off: the average of each ninth of it, from its top left to its bottom right.
enum CoverColors {
    static func colors(of url: URL?) async -> [Color]? {
        guard let url, let (data, _) = try? await URLSession.shared.data(from: url) else { return nil }
        return await colors(in: data)
    }

    /// Away from the main thread, because it decodes the picture.
    @concurrent
    private static func colors(in data: Data) async -> [Color]? {
        guard let image = CIImage(data: data) else { return nil }
        let context = CIContext()
        let width = image.extent.width / 3, height = image.extent.height / 3
        // Core Image counts from the bottom.
        let parts = [2.0, 1, 0].flatMap { row in
            [0.0, 1, 2].map { column in
                CGRect(
                    x: image.extent.minX + column * width, y: image.extent.minY + row * height,
                    width: width, height: height
                )
            }
        }
        let colors = parts.compactMap { average(of: image, in: $0, with: context) }
        return colors.count == parts.count ? colors : nil
    }

    private static func average(of image: CIImage, in part: CGRect, with context: CIContext) -> Color? {
        let filter = CIFilter.areaAverage()
        filter.inputImage = image
        filter.extent = part
        guard let output = filter.outputImage else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        context.render(
            output, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)
        )
        var hue = CGFloat.zero, saturation = CGFloat.zero, brightness = CGFloat.zero
        UIColor(red: Double(pixel[0]) / 255, green: Double(pixel[1]) / 255, blue: Double(pixel[2]) / 255, alpha: 1)
            .getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: nil)
        // An average is duller than the cover looks. Never so bright that white words on it are hard to read.
        return Color(hue: hue, saturation: min(saturation * 1.4, 0.85), brightness: min(max(brightness, 0.3), 0.62))
    }
}
