import Testing
import simd

@testable import Scanner

struct PhotoFilterTests {
    @Test func `a steady camera is photographed once`() {
        #expect(kept([0, 0, 0, 0, 0].map { camera(x: $0) }) == [false, true, false, false, false])
    }

    @Test func `moving a step takes another photo`() {
        #expect(kept([0, 0, 0.1, 0.3].map { camera(x: $0) }) == [false, true, false, true])
    }

    @Test func `turning slowly takes another photo every 15 degrees`() {
        let photos = kept(stride(from: Float(0), through: 31, by: 0.5).map { camera(degrees: $0) })
        #expect(photos.count(where: \.self) == 3)
    }

    @Test func `turning at an ordinary pace takes fewer photos and asks for a slower one`() {
        var filter = PhotoFilter()
        let photos = kept(stride(from: Float(0), through: 62, by: 2).map { camera(degrees: $0) }, by: &filter)
        #expect(photos.count(where: \.self) == 3)
        #expect(filter.isRushed)
    }

    @Test func `standing still again clears the request to slow down`() {
        var filter = PhotoFilter()
        _ = kept(stride(from: Float(0), through: 58, by: 2).map { camera(degrees: $0) }, by: &filter)
        _ = kept([camera(degrees: 80), camera(degrees: 80)], by: &filter, from: 10)
        #expect(!filter.isRushed)
    }

    @Test func `turning very fast would blur, so nothing is kept`() {
        #expect(!kept(stride(from: Float(0), through: 90, by: 15).map { camera(degrees: $0) }).contains(true))
    }

    @Test func `a short exposure allows faster turning`() {
        var filter = PhotoFilter()
        let turn = stride(from: Float(0), through: 16, by: 2).map { camera(degrees: $0) }
        #expect(kept(turn, by: &filter, exposure: 1 / 1000).count(where: \.self) == 1)
        #expect(!filter.isRushed)
    }

    private func kept(_ cameras: [simd_float4x4]) -> [Bool] {
        var filter = PhotoFilter()
        return kept(cameras, by: &filter)
    }

    /// Shows the filter one camera every tenth of a second.
    private func kept(
        _ cameras: [simd_float4x4], by filter: inout PhotoFilter, from start: Double = 0, exposure: Double = 1 / 60
    ) -> [Bool] {
        var kept: [Bool] = []
        for (index, camera) in cameras.enumerated() {
            kept.append(filter.keeps(camera, at: start + Double(index) / 10, exposure: exposure))
        }
        return kept
    }

    private func camera(x: Float = 0, degrees: Float = 0) -> simd_float4x4 {
        var camera = simd_float4x4(simd_quatf(angle: degrees * .pi / 180, axis: [0, 1, 0]))
        camera.columns.3.x = x
        return camera
    }
}
