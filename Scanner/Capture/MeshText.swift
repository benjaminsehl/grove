import ARKit

/// Builds a 3D file in the OBJ format from the surfaces LiDAR saw.
nonisolated struct MeshText {
    private(set) var text = "# Metres, Y up\n"
    private var vertexCount = 0

    mutating func add(vertices: [SIMD3<Float>], triangles: [UInt32], transform: simd_float4x4) {
        for vertex in vertices {
            let point = transform * SIMD4(vertex, 1)
            text += "v \(point.x) \(point.y) \(point.z)\n"
        }
        // OBJ counts vertices from 1, across the whole file.
        let first = vertexCount + 1
        for corner in stride(from: 0, to: triangles.count - 2, by: 3) {
            let face = triangles[corner..<corner + 3].map { String(Int($0) + first) }
            text += "f \(face.joined(separator: " "))\n"
        }
        vertexCount += vertices.count
    }

    @concurrent
    static func save(_ anchors: [ARMeshAnchor], to file: URL) async throws {
        var mesh = MeshText()
        for anchor in anchors {
            mesh.add(
                vertices: anchor.geometry.vertexList,
                triangles: anchor.geometry.triangleList,
                transform: anchor.transform
            )
        }
        try Data(mesh.text.utf8).write(to: file)
    }
}

nonisolated private extension ARMeshGeometry {
    /// ARKit stores each vertex as three floats in a row.
    var vertexList: [SIMD3<Float>] {
        let start = vertices.buffer.contents() + vertices.offset
        return (0..<vertices.count).map { index in
            let vertex = start + index * vertices.stride
            return SIMD3(
                vertex.load(as: Float.self),
                vertex.load(fromByteOffset: 4, as: Float.self),
                vertex.load(fromByteOffset: 8, as: Float.self)
            )
        }
    }

    var triangleList: [UInt32] {
        let count = faces.count * faces.indexCountPerPrimitive
        let start = faces.buffer.contents().bindMemory(to: UInt32.self, capacity: count)
        return Array(UnsafeBufferPointer(start: start, count: count))
    }
}
