import CoreVideo

public extension GreyPicture {
    /// Reads every fourth pixel of the brightness plane, which is plenty for cells this large.
    init?(_ picture: CVPixelBuffer) {
        guard CVPixelBufferLockBaseAddress(picture, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(picture, .readOnly) }
        let width = CVPixelBufferGetWidthOfPlane(picture, 0), height = CVPixelBufferGetHeightOfPlane(picture, 0)
        guard let base = CVPixelBufferGetBaseAddressOfPlane(picture, 0), width >= Self.columns * 4, height >= Self.rows * 4 else { return nil }
        let pixels = base.assumingMemoryBound(to: UInt8.self), line = CVPixelBufferGetBytesPerRowOfPlane(picture, 0)
        var cells: [Float] = []
        cells.reserveCapacity(Self.columns * Self.rows)
        for row in 0..<Self.rows {
            for column in 0..<Self.columns {
                var sum = 0, count = 0
                for y in stride(from: row * height / Self.rows, to: (row + 1) * height / Self.rows, by: 4) {
                    for x in stride(from: column * width / Self.columns, to: (column + 1) * width / Self.columns, by: 4) {
                        sum += Int(pixels[y * line + x])
                        count += 1
                    }
                }
                cells.append(Float(sum) / Float(count))
            }
        }
        self.init(cells: cells)
    }
}
