import AVFoundation
import Foundation

/// Turns one piece of video into signs. Nothing else is kept of it.
public struct SignReader {
    public var signs: Signs
    private var last: GreyPicture?

    public init(start: Int64, end: Int64) {
        signs = Signs(start: start, end: end)
        signs.child = 0
    }

    /// Takes one picture, and the people who were found in it.
    public mutating func look(at picture: CVPixelBuffer, with sightings: [Sighting], step: Int64) {
        let grey = GreyPicture(picture)
        if let last, let grey, let movement = Movement(from: last, to: grey) { signs.add(movement, for: step) }
        last = grey
        for box in sightings.filter({ $0.kind == .person }).map(\.box) {
            if box.height > signs.person {
                (signs.person, signs.personX, signs.personY) = (box.height, box.midX, box.midY)
            }
            if box.height < Signs.grownPerson { signs.child = max(signs.child ?? 0, box.height) }
        }
    }

    nonisolated(nonsending) public mutating func listen(to video: AVURLAsset) async throws {
        guard let heard = try await Ear().listen(to: video) else { return }
        (signs.voice, signs.loudness, signs.hasSound) = (heard.voice, heard.loudness, true)
    }
}
