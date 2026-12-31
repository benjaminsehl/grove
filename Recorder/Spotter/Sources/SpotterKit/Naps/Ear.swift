import AVFoundation
import SoundAnalysis

/// Listens for a child in a recorded piece, with the sound classifier that comes with macOS.
public struct Ear: Sendable {
    public struct Heard: Equatable, Sendable {
        /// How long the child was heard, in ms.
        public var voice: Int64
        /// The loudest second, in dB below full.
        public var loudness: Double
    }

    private static let voices: Set<String> = ["baby_crying", "crying_sobbing", "baby_laughter", "children_shouting", "screaming", "babble"]
    private static let leastConfidence = 0.5
    private static let rate = 16_000.0
    /// The classifier hears a second and a half at a time.
    private static let window = 1.5

    /// Collects what the classifier says. It is only used from inside `listen`, which waits for the end.
    private final class Voices: NSObject, SNResultsObserving {
        var time: Int64 = 0

        func request(_ request: any SNRequest, didProduce result: any SNResult) {
            guard let result = result as? SNClassificationResult else { return }
            let isVoice = result.classifications.contains { Ear.voices.contains($0.identifier) && $0.confidence >= Ear.leastConfidence }
            if isVoice { time += Int64(result.timeRange.duration.seconds * 1000) }
        }
    }

    public init() {}

    /// Nil when the piece has no sound.
    nonisolated(nonsending) public func listen(to video: AVURLAsset) async throws -> Heard? {
        guard
            let track = try await video.loadTracks(withMediaType: .audio).first,
            let format = AVAudioFormat(standardFormatWithSampleRate: Self.rate, channels: 1)
        else { return nil }
        let reader = try AVAssetReader(asset: video)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: Self.rate, AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true, AVLinearPCMIsNonInterleaved: true, AVLinearPCMIsBigEndianKey: false,
        ])
        reader.add(output)
        reader.startReading()

        let request = try SNClassifySoundRequest(classifierIdentifier: .version1)
        request.windowDuration = CMTime(seconds: Self.window, preferredTimescale: 48_000)
        request.overlapFactor = 0
        let analyzer = SNAudioStreamAnalyzer(format: format), voices = Voices()
        try analyzer.add(request, withObserver: voices)
        var position: AVAudioFramePosition = 0
        var second: (sum: Double, count: Int) = (0, 0), loudest = 0.0
        while let sample = output.copyNextSampleBuffer() {
            let count = AVAudioFrameCount(sample.numSamples)
            guard count > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count) else { continue }
            buffer.frameLength = count
            guard CMSampleBufferCopyPCMDataIntoAudioBufferList(sample, at: 0, frameCount: Int32(count), into: buffer.mutableAudioBufferList) == noErr,
                  let samples = buffer.floatChannelData?[0] else { continue }
            analyzer.analyze(buffer, atAudioFramePosition: position)
            position += AVAudioFramePosition(count)
            for index in 0..<Int(count) {
                second.sum += Double(samples[index]) * Double(samples[index])
                second.count += 1
                if second.count == Int(Self.rate) {
                    loudest = max(loudest, second.sum / Self.rate)
                    second = (0, 0)
                }
            }
        }
        analyzer.completeAnalysis()
        if let error = reader.error { throw error }
        guard position > 0 else { return nil }
        return Heard(voice: voices.time, loudness: 10 * log10(max(loudest, 1e-12)))
    }

    /// Names in `voices` that this macOS doesn't know.
    public static func unknownVoices() throws -> [String] {
        voices.subtracting(try SNClassifySoundRequest(classifierIdentifier: .version1).knownClassifications).sorted()
    }
}
