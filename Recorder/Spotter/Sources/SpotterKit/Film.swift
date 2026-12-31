import AVFoundation

/// Reads some pictures of a video. The Mac's video hardware does the decoding.
public enum Film {
    /// Calls `look` with a picture and its time in ms, at most once every `step` ms. Runs where the caller runs, and so
    /// does `look`.
    nonisolated(nonsending) public static func pictures(of video: AVURLAsset, every step: Int64, look: (CVPixelBuffer, Int64) throws -> Void) async throws {
        guard let track = try await video.loadTracks(withMediaType: .video).first else { return }
        let reader = try AVAssetReader(asset: video)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
        ])
        output.alwaysCopiesSampleData = false
        reader.add(output)
        reader.startReading()
        var next: Int64 = 0
        while let sample = output.copyNextSampleBuffer() {
            let time = Int64(sample.presentationTimeStamp.seconds * 1000)
            guard time >= next, let picture = sample.imageBuffer else { continue }
            next = time + step
            try autoreleasepool { try look(picture, time) }
        }
        if let error = reader.error { throw error }
    }
}
