import AVFoundation
import UniformTypeIdentifiers

extension AVURLAsset {
    /// An MP4 in memory. As files, everything that the cameras send would be written to the Mac's disk a second time.
    convenience init(mp4: Data) {
        self.init(url: URL(string: "memory:///video.mp4")!)
        let loader = Loader(data: mp4)
        resourceLoader.setDelegate(loader, queue: loader.queue)
        // The asset doesn't keep its delegate.
        objc_setAssociatedObject(self, &Loader.key, loader, .OBJC_ASSOCIATION_RETAIN)
    }
}

/// Answers AVFoundation's requests from memory.
private final class Loader: NSObject, AVAssetResourceLoaderDelegate {
    /// Only its address is used.
    nonisolated(unsafe) static var key: UInt8 = 0

    let queue = DispatchQueue(label: "video in memory")
    private let data: Data

    init(data: Data) { self.data = data }

    func resourceLoader(_ resourceLoader: AVAssetResourceLoader, shouldWaitForLoadingOfRequestedResource request: AVAssetResourceLoadingRequest) -> Bool {
        if let information = request.contentInformationRequest {
            information.contentType = UTType.mpeg4Movie.identifier
            information.contentLength = Int64(data.count)
            information.isByteRangeAccessSupported = true
        }
        if let wanted = request.dataRequest {
            let rest = data.dropFirst(Int(wanted.requestedOffset))
            wanted.respond(with: Data(wanted.requestsAllDataToEndOfResource ? rest : rest.prefix(wanted.requestedLength)))
        }
        request.finishLoading()
        return true
    }
}
