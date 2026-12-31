import CoreGraphics
import Testing
import simd

@testable import Scanner

struct PhotoRecordTests {
    @Test func `the camera matrix grows with the photo`() {
        let video = simd_float3x3(rows: [[1400, 0, 960], [0, 1400, 720], [0, 0, 1]])
        let photo = PhotoRecord.lens(
            video, from: CGSize(width: 1920, height: 1440), to: CGSize(width: 3840, height: 2880)
        )
        #expect(photo == simd_float3x3(rows: [[2800, 0, 1920], [0, 2800, 1440], [0, 0, 1]]))
    }
}
