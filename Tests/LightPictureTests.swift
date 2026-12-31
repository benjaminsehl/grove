import Foundation
import Metal
import Testing
@testable import Home

@MainActor
struct LightPictureTests {
    /// Goes through every room that has a picture. There can be none.
    @Test func `a picture comes out of its files as bright as the room says`() async throws {
        let device = try #require(MTLCreateSystemDefaultDevice())
        for folder in try RoomPictureTests.folders() { try await check(folder, on: device) }
    }

    private func check(_ folder: URL, on device: any MTLDevice) async throws {
        let picture = try await RoomPicture(folder: folder, device: device)
        #expect(picture.layers.count == picture.scene.lights.count)
        #expect(picture.layers.allSatisfy { $0.brightness.width == picture.layers[0].brightness.width })
        let day = try #require(picture.layers.first), stated = try #require(picture.scene.lights.first).mean
        let mean = try mean(of: day.brightness)
        #expect(abs(mean / stated - 1) < 0.1)
    }

    /// The average light in every direction, where the top and bottom rows of the picture cover less than the middle ones.
    private func mean(of picture: any MTLTexture) throws -> Float {
        let width = picture.width, height = picture.height, row = width * 2
        let commands = try #require(picture.device.makeCommandQueue()?.makeCommandBuffer())
        let copy = try #require(picture.device.makeBuffer(length: row * height, options: .storageModeShared))
        let encoder = try #require(commands.makeBlitCommandEncoder())
        encoder.copy(
            from: picture, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(), sourceSize: MTLSize(width: width, height: height, depth: 1),
            to: copy, destinationOffset: 0, destinationBytesPerRow: row, destinationBytesPerImage: row * height
        )
        encoder.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        let values = copy.contents().bindMemory(to: UInt16.self, capacity: width * height)
        var light: Float = 0, whole: Float = 0
        for y in stride(from: 4, to: height, by: 8) {
            let share = sin(Float.pi * Float(y) / Float(height))
            for x in stride(from: 4, to: width, by: 8) {
                light += share * min(exp2(Float(values[y * width + x]) / 65535 * 20 - 14), 3)
                whole += share
            }
        }
        return light / whole
    }
}
