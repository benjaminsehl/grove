import Foundation

/// Joins what is seen from picture to picture into moments, for one camera.
public struct Tracker: Sendable {
    /// Seen only once is more often a mistake than a visit.
    static let sightingsNeeded = 3
    /// How long someone can be out of sight and still be on the same visit.
    static let longestAbsence: Int64 = 15_000
    /// How far a box may move in a second, in box sizes.
    static let reach = 1.5
    /// A box that moved less than this, as a part of the picture, stayed where it was.
    static let stillness = 0.03
    /// How often the end of a moment is written while nobody in it moves. Someone asleep can stay for hours.
    static let restBetweenNews: Int64 = 60_000
    /// After this many points a new moment begins, because every change writes the whole path again.
    static let longestPath = 1000

    private struct Track {
        var moment: Moment
        var box: CGRect
        var sightings = 1
        /// Whether its path changed since it was last written, and how far it was written.
        var hasMoved = true
        var written: Int64 = 0

        var isKept: Bool { sightings >= Tracker.sightingsNeeded }
    }

    private let camera: String
    private var tracks: [Track] = []
    /// Over, but not written to their end yet.
    private var finished: [Moment] = []

    public init(camera: String) {
        self.camera = camera
    }

    /// Takes what one picture shows. Pictures come in order.
    public mutating func add(_ sightings: [Sighting], at time: Int64) {
        finish { time - $0.moment.end > Self.longestAbsence }
        var free = Array(tracks.indices)
        for sighting in sightings {
            let nearest = free
                .filter { tracks[$0].moment.kind == sighting.kind && canBe(tracks[$0], sighting, at: time) }
                .min { distance(tracks[$0].box, sighting.box) < distance(tracks[$1].box, sighting.box) }
            if let nearest {
                free.removeAll { $0 == nearest }
                follow(nearest, sighting, at: time)
            } else if sighting.isSure {
                begin(sighting, at: time)
            }
        }
    }

    /// The moments that changed since the last call and are sure enough to keep.
    public mutating func news() -> [Moment] {
        finish { $0.moment.path.count >= Self.longestPath }
        defer { finished = [] }
        return finished + tracks.indices.compactMap { index in
            let track = tracks[index]
            guard track.isKept, track.hasMoved || track.moment.end - track.written >= Self.restBetweenNews else { return nil }
            (tracks[index].hasMoved, tracks[index].written) = (false, track.moment.end)
            return track.moment
        }
    }

    private mutating func finish(where isOver: (Track) -> Bool) {
        finished += tracks.filter { isOver($0) && $0.isKept && $0.moment.end > $0.written }.map(\.moment)
        tracks.removeAll(where: isOver)
    }

    private mutating func begin(_ sighting: Sighting, at time: Int64) {
        let moment = Moment(
            id: "\(camera)-\(time)-\(sighting.kind.rawValue)-\(tracks.count)", camera: camera, kind: sighting.kind,
            start: time, end: time, path: [point(sighting.box, at: time)]
        )
        tracks.append(Track(moment: moment, box: sighting.box))
    }

    private mutating func follow(_ index: Int, _ sighting: Sighting, at time: Int64) {
        let track = tracks[index], new = point(sighting.box, at: time)
        tracks[index].box = sighting.box
        tracks[index].sightings += 1
        tracks[index].moment.end = time
        guard let last = track.moment.path.last, zip(last, new).dropFirst().contains(where: { abs($0 - $1) >= Self.stillness }) else { return }
        // Where it was until now comes first, or it would seem to have been on its way all along.
        if Double(track.moment.end) > last[0] { tracks[index].moment.path.append(point(track.box, at: track.moment.end)) }
        tracks[index].moment.path.append(new)
        tracks[index].hasMoved = true
    }

    private func canBe(_ track: Track, _ sighting: Sighting, at time: Int64) -> Bool {
        let seconds = max(0.5, Double(time - track.moment.end) / 1000)
        let size = max(track.box.width, track.box.height, sighting.box.width, sighting.box.height)
        return distance(track.box, sighting.box) < size * Self.reach * seconds
    }

    private func distance(_ a: CGRect, _ b: CGRect) -> Double {
        hypot(a.midX - b.midX, a.midY - b.midY)
    }

    private func point(_ box: CGRect, at time: Int64) -> [Double] {
        [Double(time)] + [box.minX, box.minY, box.width, box.height].map { (Double($0) * 1000).rounded() / 1000 }
    }
}
