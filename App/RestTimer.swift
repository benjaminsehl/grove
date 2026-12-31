import Observation

/// Notices when nobody has touched the iPad for a while.
@MainActor
@Observable
final class RestTimer {
    private(set) var isResting = false

    private let delay: Duration
    private var isReady = false
    private var isHeld = false
    private var countdown: Task<Void, Never>?

    /// The delay has to be shorter than the iPad's shortest Auto-Lock, two minutes, or the screen turns off first.
    init(delay: Duration = .seconds(60)) {
        self.delay = delay
    }

    /// It rests only while it is ready, such as plugged in with the app open.
    func setReady(_ isReady: Bool) {
        self.isReady = isReady
        wake()
    }

    /// Never rests while someone watches a camera, which takes no touches.
    func hold(_ isHeld: Bool) {
        self.isHeld = isHeld
        wake()
    }

    /// Starts the wait again. While resting, a touch may be for a scene, so it changes nothing by itself.
    func touched() {
        if !isResting { wake() }
    }

    func wake() {
        isResting = false
        countdown?.cancel()
        guard isReady, !isHeld else { return }
        countdown = Task {
            try? await Task.sleep(for: delay)
            if !Task.isCancelled { isResting = true }
        }
    }
}
