import AVFoundation
import Testing
@testable import SpotterKit

struct FilmTests {
    @Test func aVideoInMemoryReadsLikeTheFile() async throws {
        let file = URL.temporaryDirectory.appending(path: "\(UUID()).mp4")
        defer { try? FileManager.default.removeItem(at: file) }
        try await film(20, to: file)
        let fromFile = try await times(in: AVURLAsset(url: file))
        let fromMemory = try await times(in: AVURLAsset(mp4: Data(contentsOf: file)))
        #expect(fromFile.count == 4)
        #expect(fromMemory == fromFile)
    }

    @Test func aBrokenVideoIsAnError() async {
        await #expect(throws: (any Error).self) { try await times(in: AVURLAsset(mp4: Data(repeating: 1, count: 1000))) }
    }

    private func times(in video: AVURLAsset) async throws -> [Int64] {
        var times: [Int64] = []
        try await Film.pictures(of: video, every: 500) { _, time in times.append(time) }
        return times
    }

    /// Ten grey pictures a second.
    private func film(_ count: Int, to file: URL) async throws {
        let writer = try AVAssetWriter(outputURL: file, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 320, AVVideoHeightKey: 240,
        ])
        let pictures = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input)
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        var picture: CVPixelBuffer?
        CVPixelBufferCreate(nil, 320, 240, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, nil, &picture)
        for index in 0..<count {
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
            pictures.append(try #require(picture), withPresentationTime: CMTime(value: Int64(index), timescale: 10))
        }
        input.markAsFinished()
        await writer.finishWriting()
    }
}
