import AVFoundation

/// Hands over one photo when the camera has finished it.
nonisolated final class PhotoCapture: NSObject, AVCapturePhotoCaptureDelegate {
    private let continuation: CheckedContinuation<Data, any Error>

    init(_ continuation: CheckedContinuation<Data, any Error>) {
        self.continuation = continuation
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?) {
        if let data = photo.fileDataRepresentation(), error == nil {
            continuation.resume(returning: data)
        } else {
            continuation.resume(throwing: error ?? CocoaError(.fileReadCorruptFile))
        }
    }
}
