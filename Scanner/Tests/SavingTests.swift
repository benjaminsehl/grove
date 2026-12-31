import Foundation
import Testing
import simd

@testable import Scanner

struct SavingTests {
    private struct Reading: Codable, Equatable {
        var distance: Float
        var corner: SIMD3<Float>
        var width: Double
    }

    @Test func `numbers that aren't finite are saved and read back`() throws {
        let reading = Reading(distance: .infinity, corner: [1, -.infinity, .nan], width: .nan)
        #expect(throws: EncodingError.self) { try JSONEncoder().encode(reading) }

        let read = try ScanJSON.decode(Reading.self, from: ScanJSON.encode(reading))
        #expect(read.distance == .infinity)
        #expect(read.corner.x == 1)
        #expect(read.corner.y == -.infinity)
        #expect(read.corner.z.isNaN)
        #expect(read.width.isNaN)
    }

    @Test func `a step that fails doesn't stop the next one`() async {
        var steps = SaveSteps()
        let first: Int? = await steps.run("first") { throw CocoaError(.fileWriteOutOfSpace) }
        let second: Int? = await steps.run("second") { 2 }

        #expect(first == nil)
        #expect(second == 2)
        #expect(steps.problems.count == 1)
        #expect(steps.problems.first?.hasPrefix("first: ") == true)
    }
}
