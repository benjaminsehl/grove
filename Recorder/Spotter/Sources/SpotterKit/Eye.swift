import CoreML
import Foundation
import Vision

/// Finds people, cats and dogs in a picture with the detectors that come with macOS, on the Neural Engine.
public struct Eye: Sendable {
    private static let leastConfidence: VNConfidence = 0.5
    private static let sureConfidence: VNConfidence = 0.6

    public init() {}

    public func look(at picture: CVPixelBuffer) throws -> [Sighting] {
        try look(with: VNImageRequestHandler(cvPixelBuffer: picture))
    }

    public func look(at file: URL) throws -> [Sighting] {
        try look(with: VNImageRequestHandler(url: file))
    }

    private func look(with handler: VNImageRequestHandler) throws -> [Sighting] {
        let people = VNDetectHumanRectanglesRequest()
        people.upperBodyOnly = false
        let animals = VNRecognizeAnimalsRequest()
        try [people, animals].forEach(useNeuralEngine)
        try handler.perform([people, animals])
        return sightings(.person, people.results) + sightings(.animal, animals.results)
    }

    private func sightings(_ kind: Sighting.Kind, _ found: [VNDetectedObjectObservation]?) -> [Sighting] {
        (found ?? []).filter { $0.confidence >= Self.leastConfidence }.map {
            // Vision counts from the bottom.
            let box = $0.boundingBox
            return Sighting(
                kind: kind, box: CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height),
                isSure: $0.confidence >= Self.sureConfidence
            )
        }
    }

    /// The names of what does the main work, to check that it isn't the processor.
    public func devices() throws -> [String] {
        let request = VNDetectHumanRectanglesRequest()
        try useNeuralEngine(request)
        return try request.supportedComputeStageDevices[.main, default: []].map { "\($0)" }
            + ["in use: \(request.computeDevice(for: .main).map { "\($0)" } ?? "Vision decides")"]
    }

    private func useNeuralEngine(_ request: VNRequest) throws {
        let engine = try request.supportedComputeStageDevices[.main]?.first {
            if case .neuralEngine = $0 { true } else { false }
        }
        if let engine { request.setComputeDevice(engine, for: .main) }
    }
}
