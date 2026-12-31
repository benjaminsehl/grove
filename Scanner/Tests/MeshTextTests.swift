import Testing
import simd

@testable import Scanner

struct MeshTextTests {
    @Test func `a second surface is moved into place and numbered after the first`() {
        let triangle: [SIMD3<Float>] = [[0, 0, 0], [1, 0, 0], [0, 1, 0]]
        var up = matrix_identity_float4x4
        up.columns.3.y = 2
        var mesh = MeshText()
        mesh.add(vertices: triangle, triangles: [0, 1, 2], transform: matrix_identity_float4x4)
        mesh.add(vertices: triangle, triangles: [0, 1, 2], transform: up)

        let lines = mesh.text.split(separator: "\n")
        #expect(lines.contains("v 0.0 3.0 0.0"))
        #expect(lines.filter { $0.hasPrefix("f") } == ["f 1 2 3", "f 4 5 6"])
    }
}
