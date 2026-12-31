import CoreTransferable
import Foundation

extension CameraClip: Transferable {
    /// Such as "Porch, Dec 28 at 4:12 PM".
    var title: String { "\(camera.name), \(time.start.formatted(date: .abbreviated, time: .shortened))" }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .mpeg4Movie) { clip in
            SentTransferredFile(try await clip.file())
        }
        .suggestedFileName { "\($0.camera.name) \($0.time.start.formatted(.iso8601.year().month().day())).mp4" }
    }
}
