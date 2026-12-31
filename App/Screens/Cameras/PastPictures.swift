import AVFoundation
import Observation
import UIKit

/// Small pictures of what the cameras recorded, taken from the recorder's preview films. They are only kept in memory.
@MainActor
@Observable
final class PastPictures {
    static let shared = PastPictures()

    /// What each camera saw at the chosen moment.
    private(set) var latest: [Camera.ID: UIImage] = [:]

    @ObservationIgnored private var wanted: [Camera.ID: Date] = [:]
    @ObservationIgnored private var working: Set<Camera.ID> = []
    @ObservationIgnored private var films: [Camera.ID: [Film]] = [:]
    @ObservationIgnored private let strip = NSCache<NSString, UIImage>()
    private static let mostFilms = 8
    /// A film has a picture every few seconds.
    private static let tolerance = CMTime(seconds: 4, preferredTimescale: 600)

    private init() {
        strip.countLimit = 200
    }

    private struct Film {
        let time: DateInterval
        let maker: AVAssetImageGenerator
        let length: CMTime
    }

    /// Gets a camera's picture of a moment. While it is busy with one, only the last moment asked for counts.
    func show(_ camera: Camera.ID, at date: Date, from history: CameraHistory) {
        wanted[camera] = date
        guard working.insert(camera).inserted else { return }
        Task {
            defer { working.remove(camera) }
            while let date = wanted.removeValue(forKey: camera) {
                if let picture = await picture(of: camera, at: date, from: history) { latest[camera] = picture }
            }
        }
    }

    /// Forgets the chosen moment, so it doesn't flash up the next time.
    func clear() {
        wanted = [:]
        latest = [:]
    }

    /// A picture for the strip under a camera.
    func small(of camera: Camera.ID, at date: Date, from history: CameraHistory) async -> UIImage? {
        let key = "\(camera) \(date.timeIntervalSince1970)" as NSString
        if let picture = strip.object(forKey: key) { return picture }
        guard let picture = await picture(of: camera, at: date, from: history) else { return nil }
        strip.setObject(picture, forKey: key)
        return picture
    }

    private func picture(of camera: Camera.ID, at date: Date, from history: CameraHistory) async -> UIImage? {
        guard let film = await film(of: camera, at: date, from: history) else { return nil }
        // The newest moments come as a film of one picture, which is over at once.
        let time = min(CMTime(seconds: max(0, date.timeIntervalSince(film.time.start)), preferredTimescale: 600), film.length)
        // Its async version would take the maker off the main actor.
        let picture = await withCheckedContinuation { done in
            film.maker.generateCGImageAsynchronously(for: time) { picture, _, _ in done.resume(returning: picture) }
        }
        return picture.map { UIImage(cgImage: $0) }
    }

    private func film(of camera: Camera.ID, at date: Date, from history: CameraHistory) async -> Film? {
        if let film = films[camera]?.last(where: { $0.time.contains(date) }) { return film }
        guard let found = try? await history.film(from: camera, at: date) else { return nil }
        let asset = AVURLAsset(url: found.file)
        guard let length = try? await asset.load(.duration) else { return nil }
        let maker = AVAssetImageGenerator(asset: asset)
        maker.requestedTimeToleranceBefore = Self.tolerance
        maker.requestedTimeToleranceAfter = Self.tolerance
        maker.maximumSize = CGSize(width: 640, height: 0)
        let film = Film(time: found.time, maker: maker, length: length)
        films[camera, default: []].append(film)
        if films[camera, default: []].count > Self.mostFilms { films[camera]?.removeFirst() }
        return film
    }
}
