import Observation
import simd

/// Controls the real lights by touching their lamps in a room's picture: a tap switches, and a drag up or down dims.
@MainActor
@Observable
final class LampTouches {
    /// The lamp to name on the screen, while it is touched and a moment after.
    var lamp: Room? { touched.flatMap { layer in store.house.flatMap { scene.lamp(layer, in: $0) } } }
    /// Whether a drag has reached the top or the bottom.
    private(set) var isAtEnd = false
    private(set) var taps = 0

    private let scene: RoomPicture.Scene
    private let store: HouseStore
    private var touched: Int?
    private var drag: LightDrag?
    private var level = 0.0
    private var hiding: Task<Void, Never>?

    /// How far a finger moves from dark to full, in points.
    private static let travel = 280.0

    init(scene: RoomPicture.Scene, store: HouseStore) {
        self.scene = scene
        self.store = store
    }

    /// Switches the lamp there. Returns false when there is none.
    func tap(toward direction: SIMD3<Float>, finger: Float) -> Bool {
        guard let (layer, lamp) = find(toward: direction, finger: finger) else { return false }
        show(layer)
        hideSoon()
        taps += 1
        store.toggle(lamp)
        return true
    }

    /// Takes hold of a lamp. Returns false when there is none that can dim, so the drag can look around instead.
    func startDrag(toward direction: SIMD3<Float>, finger: Float) -> Bool {
        guard let (layer, lamp) = find(toward: direction, finger: finger), !lamp.dimmers.isEmpty else { return false }
        show(layer)
        drag = LightDrag(lamp.lights, in: store)
        level = lamp.brightness
        isAtEnd = false
        return true
    }

    /// Up is brighter. Turning back at the top or the bottom works at once, however far the finger went past it.
    func drag(up points: Double) {
        guard let drag else { return }
        level = min(max(level + points / Self.travel, 0), 1)
        isAtEnd = level == 0 || level == 1
        drag.move(to: level)
    }

    func endDrag() {
        guard let drag else { return }
        drag.end()
        self.drag = nil
        hideSoon()
    }

    private func find(toward direction: SIMD3<Float>, finger: Float) -> (Int, Room)? {
        guard let house = store.house, let layer = scene.lamp(toward: direction, finger: finger),
              let lamp = scene.lamp(layer, in: house)
        else { return nil }
        return (layer, lamp)
    }

    private func show(_ layer: Int) {
        hiding?.cancel()
        touched = layer
    }

    private func hideSoon() {
        hiding = Task {
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { touched = nil }
        }
    }
}
