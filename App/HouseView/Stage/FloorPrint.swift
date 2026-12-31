import CoreGraphics
import Foundation
import Metal

/// Everything that decides how a floor's picture looks right now.
struct FloorLook: Equatable, Sendable {
    let scene: FloorScene
    /// The light of each glow, by its file.
    let glows: [String: GlowLight]
    let light: HouseLight
    let hasCar, isCharging: Bool
    /// In pixels. No larger than it is on the screen.
    let width, height: Int

    /// - Parameter density: how many pixels a metre of the house takes on the screen.
    init(_ match: FloorScenes.Match, light: HouseLight, car: Car?, density: CGFloat) {
        scene = match.scene
        glows = match.glows
        self.light = light
        hasCar = car?.isInGarage == true
        isCharging = hasCar && car?.charging == .charging
        let share = min(density * (scene.place?.width ?? 0) / scene.size.width, 1)
        width = max(Int((scene.size.width * share).rounded(.up)), 1)
        height = max(Int((scene.size.height * share).rounded(.up)), 1)
    }

    /// The pictures that go into the print. Most lamps are off, so theirs can stay on disk.
    var pictures: [URL] {
        let car = hasCar ? scene.car : nil
        let glows = scene.spaces.flatMap { $0.glows ?? [] }.map(\.file).filter { (self.glows[$0]?.level ?? 0) > 0 }
        return [scene.base] + ([car?.file, isCharging ? car?.charging.file : nil].compactMap(\.self) + glows).map(scene.url(of:))
    }

    /// Whether the picture only ends where the garden slowly fades out. Such an edge needs less detail.
    var endsSoftly: Bool { scene.isMain && (scene.role == nil || scene.role == .closed) }
}

/// A floor's picture with the light of its rooms already in it, for the GPU. Never changes after it was made.
final class FloorPrint: @unchecked Sendable {
    let look: FloorLook
    let brightness, color, solidity: any MTLTexture
    let heights: Heights?

    /// How high everything is and where walls are cut, and how far up the walls reach.
    struct Heights: @unchecked Sendable {
        let tops, reach: any MTLTexture
    }

    init(look: FloorLook, parts: (brightness: any MTLTexture, color: any MTLTexture, solidity: any MTLTexture), heights: Heights?) {
        self.look = look
        (brightness, color, solidity) = parts
        self.heights = heights
    }
}
