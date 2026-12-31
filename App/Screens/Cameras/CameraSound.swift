import AVFoundation
import Synchronization
@preconcurrency import WebRTC

/// Plays the sound of direct video. WebRTC's own way would turn on the microphone and stop the music, even while silent.
final class CameraSound: NSObject, RTCAudioDevice, Sendable {
    /// WebRTC calls from its own threads, so all of it is behind one lock.
    private struct State {
        var source: (any RTCAudioDeviceDelegate)?
        var engine: AVAudioEngine?
        var isOn = false
        var hasVideo = false

        /// Plays when there is something to hear and someone wants to.
        mutating func update() {
            guard isOn, hasVideo, let source else {
                engine?.stop()
                engine = nil
                return
            }
            if engine == nil { engine = Self.engine(playing: source) }
        }

        private static func engine(playing source: any RTCAudioDeviceDelegate) -> AVAudioEngine? {
            // WebRTC gives whole numbers, which the engine turns into its own kind.
            guard
                let given = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: CameraSound.rate, channels: 1, interleaved: true),
                let played = AVAudioFormat(standardFormatWithSampleRate: CameraSound.rate, channels: 1)
            else { return nil }
            nonisolated(unsafe) let read = source.getPlayoutData
            let node = AVAudioSourceNode(format: given) { _, time, count, output in
                var flags = AudioUnitRenderActionFlags()
                return read(&flags, time, 0, count, output)
            }
            let engine = AVAudioEngine()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: played)
            try? engine.start()
            return engine
        }
    }

    private static let rate = 48_000.0
    private let state = Mutex(State())

    override init() {
        super.init()
        // Such as when headphones are taken out, which stops the engine. It can't be replaced while it says so.
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: nil) { [weak self] _ in
            Task { self?.restart() }
        }
    }

    func turn(on isOn: Bool) {
        state.withLock {
            $0.isOn = isOn
            $0.update()
        }
    }

    private func restart() {
        state.withLock {
            $0.engine?.stop()
            $0.engine = nil
            $0.update()
        }
    }

    // MARK: - What WebRTC asks

    var deviceOutputSampleRate: Double { Self.rate }
    var outputIOBufferDuration: TimeInterval { 0.01 }
    var outputNumberOfChannels: Int { 1 }
    var outputLatency: TimeInterval { AVAudioSession.sharedInstance().outputLatency }
    var isInitialized: Bool { state.withLock { $0.source != nil } }
    var isPlayoutInitialized: Bool { isInitialized }
    var isPlaying: Bool { state.withLock { $0.hasVideo } }

    func initialize(with delegate: any RTCAudioDeviceDelegate) -> Bool {
        nonisolated(unsafe) let source = delegate
        state.withLock { $0.source = source }
        return true
    }

    func terminateDevice() -> Bool {
        state.withLock {
            $0.source = nil
            $0.update()
        }
        return true
    }

    func initializePlayout() -> Bool { true }

    func startPlayout() -> Bool { play(true) }

    func stopPlayout() -> Bool { play(false) }

    private func play(_ hasVideo: Bool) -> Bool {
        state.withLock {
            $0.hasVideo = hasVideo
            $0.update()
        }
        return true
    }

    // It never records.
    var deviceInputSampleRate: Double { Self.rate }
    var inputIOBufferDuration: TimeInterval { 0.01 }
    var inputNumberOfChannels: Int { 0 }
    var inputLatency: TimeInterval { 0 }
    var isRecordingInitialized: Bool { false }
    var isRecording: Bool { false }
    func initializeRecording() -> Bool { false }
    func startRecording() -> Bool { false }
    func stopRecording() -> Bool { true }
}
