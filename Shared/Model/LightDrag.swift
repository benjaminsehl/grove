import Foundation

/// Lights that follow a finger. Every move shows at once, while the house gets only as many as it can keep up with,
/// and always the last one.
@MainActor
final class LightDrag {
    private let store: HouseStore
    private let id = UUID()
    /// The lights that were on, or every dimmer when it was dark.
    private let dimmers: [Light.ID]
    /// The bottom of the range also turns off lights that can't dim.
    private let turnedOff: [Light.ID]
    /// How long a light gets between two steps.
    private let pause: Duration
    private var level: Double?
    private var next: HouseCommand?
    private var sending: Task<Void, Never>?
    private var isWaiting = false

    init(_ lights: [Light], in store: HouseStore, pause: Duration = .milliseconds(150)) {
        self.store = store
        self.pause = pause
        let all = lights.filter { $0.isDimmable && $0.state != .unreachable }
        let lit = all.filter(\.state.isOn)
        let dimmers = (lit.isEmpty ? all : lit).map(\.id)
        self.dimmers = dimmers
        turnedOff = lights.filter { $0.state.isOn || dimmers.contains($0.id) }.map(\.id)
    }

    func move(to level: Double) {
        let level = (min(max(level, 0), 1) * 100).rounded() / 100
        guard !dimmers.isEmpty, level != self.level else { return }
        self.level = level
        let step: HouseCommand = level > 0 ? .dim(dimmers, to: level) : .turnOff(dimmers)
        store.hold(step, as: id)
        next = step
        if sending == nil { sending = Task { await send() } }
    }

    /// Asks for the last level again, because a step in between can get lost. That one is checked.
    func end() {
        guard let level else { return }
        self.level = nil
        next = nil
        sending?.cancel()
        Task {
            // The last level mustn't overtake a step that is still on its way, but a slow light can't hold it up for long.
            let deadline = ContinuousClock.now + .seconds(1)
            while isWaiting, ContinuousClock.now < deadline { try? await Task.sleep(for: .milliseconds(10)) }
            await store.finish(level > 0 ? .dim(dimmers, to: level) : .turnOff(turnedOff), as: id)
        }
    }

    private func send() async {
        while let step = next, !Task.isCancelled {
            next = nil
            isWaiting = true
            await store.follow(step)
            isWaiting = false
            try? await Task.sleep(for: pause)
        }
        sending = nil
    }
}
