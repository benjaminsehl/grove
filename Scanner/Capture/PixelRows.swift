import CoreVideo
import Foundation

nonisolated extension CVPixelBuffer {
    /// The picture's bytes with the padding at the end of each row left out.
    func rows(bytesPerPixel: Int) -> Data {
        CVPixelBufferLockBaseAddress(self, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(self, .readOnly) }
        guard let start = CVPixelBufferGetBaseAddress(self) else { return Data() }
        let rowLength = CVPixelBufferGetWidth(self) * bytesPerPixel
        var data = Data(capacity: rowLength * CVPixelBufferGetHeight(self))
        for row in 0..<CVPixelBufferGetHeight(self) {
            let bytes = UnsafeRawBufferPointer(
                start: start + row * CVPixelBufferGetBytesPerRow(self), count: rowLength
            )
            data.append(contentsOf: bytes)
        }
        return data
    }
}
