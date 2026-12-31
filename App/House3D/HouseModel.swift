import MetalKit

/// The outside of the house, from every side: one buffer with all its shapes, and the pictures that go on them.
@MainActor
final class HouseModel {
    /// What `mesh.json` says about the buffer.
    struct Contents: Decodable, Sendable {
        /// Where a list starts in the buffer, how many numbers it has, and of which kind.
        struct Part: Decodable, Sendable {
            let start: Int
            let count: Int

            init(from decoder: any Decoder) throws {
                var values = try decoder.unkeyedContainer()
                start = try values.decode(Int.self)
                count = try values.decode(Int.self)
            }
        }

        let parts: [String: Part]
        let plants: [String]
        let lamps: [SIMD3<Float>]
        /// The middle of the ground's picture and how wide it is.
        let ground: SIMD3<Float>
    }

    enum Picture: String, CaseIterable {
        case solidColor = "solid-color.jpg", solidLight = "solid-light.jpg", carColor = "car-color.jpg", carLight = "car-light.jpg"
        case groundColor = "ground-color.jpg", groundLight = "ground-light.jpg"
        case leavesColor = "leaves-color.jpg", leavesShape = "leaves-shape.png"
        case brick = "brick.jpg", slate = "slate.jpg"
    }

    enum LoadError: Error { case unreadable }

    let contents: Contents
    let shapes: any MTLBuffer
    let lamps: any MTLBuffer
    private let pictures: [Picture: any MTLTexture]

    init(device: any MTLDevice) async throws {
        guard let folder = Bundle.main.resourceURL?.appending(path: "House") else { throw LoadError.unreadable }
        contents = try JSONDecoder().decode(Contents.self, from: Data(contentsOf: folder.appending(path: "mesh.json")))
        let shapes = try await Self.shapes(in: folder)
        // Three numbers for each lamp, without the fourth that Swift adds.
        let lamps = contents.lamps.flatMap { [$0.x, $0.y, $0.z] }
        guard let buffer = shapes.withUnsafeBytes({ bytes in
            bytes.baseAddress.flatMap { device.makeBuffer(bytes: $0, length: bytes.count) }
        }), let lampBuffer = device.makeBuffer(bytes: lamps, length: lamps.count * MemoryLayout<Float>.stride) else { throw LoadError.unreadable }
        self.shapes = buffer
        self.lamps = lampBuffer
        let loader = MTKTextureLoader(device: device)
        var pictures: [Picture: any MTLTexture] = [:]
        // One after the other, because unpacking takes several times their size in memory.
        for picture in Picture.allCases {
            pictures[picture] = try await loader.newTexture(
                URL: folder.appending(path: picture.rawValue),
                options: [.SRGB: false, .generateMipmaps: true, .textureStorageMode: MTLStorageMode.private.rawValue]
            )
        }
        self.pictures = pictures
    }

    subscript(picture: Picture) -> (any MTLTexture)? { pictures[picture] }

    func start(of part: String) -> Int { contents.parts[part]?.start ?? 0 }
    func count(of part: String) -> Int { contents.parts[part]?.count ?? 0 }

    @concurrent
    private nonisolated static func shapes(in folder: URL) async throws -> Data {
        try Data(contentsOf: folder.appending(path: "mesh.bin"))
    }
}
