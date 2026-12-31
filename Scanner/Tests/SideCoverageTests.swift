import Testing
import simd

@testable import Scanner

struct SideCoverageTests {
    @Test func `walking all the way around covers every side`() {
        #expect(coverage(through: 355).covered == SideCoverage.sides)
    }

    @Test func `walking half way around covers half the sides`() {
        #expect(coverage(through: 175).covered == SideCoverage.sides / 2)
    }

    @Test func `standing in one place covers one side`() {
        #expect(coverage(through: 5).covered == 1)
        #expect(SideCoverage().covered == 0)
    }

    @Test func `looking straight down isn't a side`() {
        var coverage = SideCoverage()
        coverage.add(simd_float4x4(simd_quatf(angle: -.pi / 2, axis: [1, 0, 0])))
        #expect(coverage.covered == 0)
    }

    /// Photos every 10 degrees around a point away from where the scan started, all facing it.
    private func coverage(through end: Float) -> SideCoverage {
        var coverage = SideCoverage()
        for degrees in stride(from: Float(5), through: end, by: 10) {
            let angle = degrees * .pi / 180
            let out = SIMD3<Float>(cos(angle), 0, sin(angle))
            // The camera looks along its own -Z, so its Z axis points away from the piece.
            var camera = simd_float4x4(simd_quatf(from: [0, 0, 1], to: out))
            camera.columns.3 = SIMD4(SIMD3(3, 1, -2) + out * 1.5, 1)
            coverage.add(camera)
        }
        return coverage
    }
}
