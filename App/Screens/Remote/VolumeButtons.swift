import AVFoundation
import MediaPlayer
import SwiftUI

/// Hears the volume buttons of the phone while it is on screen. The system only tells how loud the phone is, so each
/// press is put back at once, and the phone is as loud as before when this goes away.
struct VolumeButtons: UIViewRepresentable {
    let onPress: (_ isLouder: Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    /// The system keeps its own volume display away while one of these is in the window.
    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView()
        view.alpha = 0.001
        view.isUserInteractionEnabled = false
        view.accessibilityElementsHidden = true
        context.coordinator.onPress = onPress
        context.coordinator.start(with: view)
        return view
    }

    func updateUIView(_ view: MPVolumeView, context: Context) {
        context.coordinator.onPress = onPress
    }

    static func dismantleUIView(_ view: MPVolumeView, coordinator: Coordinator) {
        coordinator.stop(with: view)
    }

    @MainActor
    final class Coordinator {
        var onPress: (Bool) -> Void = { _ in }
        private let session = AVAudioSession.sharedInstance()
        private var observation: NSKeyValueObservation?
        private weak var view: MPVolumeView?
        private var original: Float = 0
        /// Where the phone's volume waits: never at an end, where a press wouldn't change it.
        private var resting: Float = 0

        func start(with view: MPVolumeView) {
            // Only an active session hears the buttons. This one leaves other sound alone.
            try? session.setCategory(.ambient, options: .mixWithOthers)
            try? session.setActive(true)
            self.view = view
            original = session.outputVolume
            resting = min(max(original, 0.2), 0.8)
            observation = session.observe(\.outputVolume, options: .new) { [weak self] _, change in
                guard let volume = change.newValue else { return }
                Task { @MainActor in self?.hear(volume) }
            }
            if resting != original {
                Task {
                    // The slider only works once it is in the window.
                    try? await Task.sleep(for: .milliseconds(100))
                    if observation != nil { set(resting) }
                }
            }
        }

        /// The system shows its volume display for any change without such a view in the window, so this one stays there a
        /// moment longer when there is something to put back.
        func stop(with view: MPVolumeView) {
            observation = nil
            guard abs(session.outputVolume - original) > 0.01 else { return }
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            Task {
                scenes.lazy.compactMap(\.keyWindow).first?.addSubview(view)
                try? await Task.sleep(for: .milliseconds(100))
                set(original)
                try? await Task.sleep(for: .seconds(1))
                view.removeFromSuperview()
            }
        }

        /// The view may only make its slider once it is on screen, so this looks for it each time.
        private func set(_ volume: Float) {
            view?.subviews.lazy.compactMap { $0 as? UISlider }.first?.value = volume
        }

        private func hear(_ volume: Float) {
            guard observation != nil, abs(volume - resting) > 0.01 else { return }
            onPress(volume > resting)
            set(resting)
        }
    }
}
