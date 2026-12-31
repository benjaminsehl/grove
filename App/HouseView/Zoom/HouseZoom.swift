import Metal
import Observation
import SwiftUI

/// The move from the house into a room. It covers the screen while the room's page opens under it, and leaves once the
/// room is there.
@MainActor
@Observable
final class HouseZoom {
    private(set) var renderer: HouseReliefRenderer?
    @ObservationIgnored private var isWaiting = false
    @ObservationIgnored private var hasArrived = false
    /// The picture of the room it flies to, which loads on the way.
    @ObservationIgnored private var coming: (folder: URL, picture: Task<RoomPicture, any Error>)?

    /// Gets everything ready that the first zoom would otherwise wait for.
    func prepare() async {
        _ = try? await HouseReliefKit.shared.value
        await RoomPictureRenderer.prepare()
    }

    /// The picture of a room, if the zoom has already started to load it.
    func picture(in folder: URL) async throws -> RoomPicture? {
        guard let coming, coming.folder == folder else { return nil }
        self.coming = nil
        return try await coming.picture.value
    }

    /// Flies to a room, and opens its page on the way. Without a picture to fly through, the page just opens.
    func enter(_ entrance: RoomEntrance, in screen: CGRect, light: HouseLight, open: () -> Void) async {
        guard renderer == nil, !isWaiting else { return }
        isWaiting = true
        defer {
            isWaiting = false
            coming = nil
        }
        if let folder = RoomPicture.folder(named: entrance.space.name), let device = MTLCreateSystemDefaultDevice() {
            coming = (folder, Task { try await RoomPicture(folder: folder, device: device) })
        }
        let back = light.sky.middleColor
        // A room without a look-around is only seen from closer by.
        let limit: Float = entrance.hasPicture ? 0.84 : 0.5
        guard let flight = entrance.flight(in: screen), let place = entrance.scene.place, let depths = entrance.scene.depths,
              let picture = await entrance.scene.lit(for: entrance.rooms, car: entrance.car, in: light, on: back),
              let renderer = try? await HouseReliefRenderer(
                  flight: flight, place: place, picture: picture, depths: depths, back: back.resolve(in: EnvironmentValues()), limit: limit
              )
        else { return open() }
        hasArrived = !entrance.hasPicture
        withAnimation(.easeOut(duration: 0.2)) { self.renderer = renderer }
        try? await Task.sleep(for: .seconds(0.25))
        open()
        try? await Task.sleep(for: .seconds(entrance.hasPicture ? 0.6 : 0.35))
        // A room that doesn't load shows why, so don't cover it for long.
        for _ in 0..<40 where !hasArrived { try? await Task.sleep(for: .milliseconds(50)) }
        if entrance.hasPicture { renderer.limit = 1 }
        withAnimation(.easeInOut(duration: 0.35)) { self.renderer = nil }
    }

    /// The room's picture is ready under the zoom.
    func arrive() { hasArrived = true }
}

private extension RoomEntrance {
    func flight(in screen: CGRect) -> HouseFlight? {
        guard let relief = scene.relief, let place = scene.place, let stand = space.stand else { return nil }
        return HouseFlight(relief: relief, place: place, frame: frame.offsetBy(dx: -screen.minX, dy: -screen.minY), stand: stand)
    }
}
