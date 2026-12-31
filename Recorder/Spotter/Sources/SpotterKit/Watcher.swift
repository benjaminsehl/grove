import AVFoundation

/// Looks at everything one camera records, a few seconds after it happened.
public struct Watcher: Sendable {
    /// Two pictures a second are enough to follow someone who walks.
    private static let step: Int64 = 500
    /// How often it tells how far it got, in milliseconds.
    private static let reportEvery: Int64 = 60_000
    private static let restAfterFailure = Duration.seconds(10)

    private let camera: RecorderClient.Camera
    private let recorder: RecorderClient
    private let eye = Eye()

    public init(camera: RecorderClient.Camera, recorder: RecorderClient) {
        self.camera = camera
        self.recorder = recorder
    }

    /// With `naps` it also goes back to what it missed while it was off, up to the day that the recorder lists.
    public func run(from start: Int64, naps: NapWatch? = nil) async {
        var tracker = Tracker(camera: camera.name), naps = naps
        var time = naps.map { $0.end ?? 0 } ?? start
        var reported: Int64 = 0
        while !Task.isCancelled {
            do {
                for piece in try await recorder.pieces(of: camera.name, after: time) {
                    let video = try await recorder.video(of: camera.name, piece: piece)
                    let seen = await look(at: video, of: piece, isForNaps: naps != nil)
                    if piece.start >= start {
                        for (sightings, time) in seen.sightings { tracker.add(sightings, at: time) }
                        for moment in tracker.news() { try await keep(moment) }
                    }
                    if let signs = seen.signs { await note(signs, in: &naps) }
                    time = piece.end
                    if !seen.sightings.isEmpty, time - reported >= Self.reportEvery {
                        try await recorder.report(camera.name, watchedUntil: time)
                        reported = time
                    }
                }
            } catch {
                guard !Task.isCancelled else { return }
                print("\(camera.name): \(error)")
                try? await Task.sleep(for: Self.restAfterFailure)
            }
        }
    }

    /// A moment that the recorder refuses would be refused again, so it is only logged.
    private func keep(_ moment: Moment) async throws {
        do {
            try await recorder.keep(moment)
        } catch let failure as RecorderClient.Failure where failure.status == 400 {
            print("\(camera.name): moment \(moment.id): \(failure)")
        }
    }

    /// What two pictures a second show. Video that was damaged on its way from the camera stays unreadable, so the rest
    /// of such a piece is skipped.
    private func look(at video: AVURLAsset, of piece: RecorderClient.Piece, isForNaps: Bool) async -> (sightings: [([Sighting], Int64)], signs: Signs?) {
        var seen: [([Sighting], Int64)] = []
        var signs = SignReader(start: piece.start, end: piece.end)
        do {
            try await Film.pictures(of: video, every: Self.step) { picture, time in
                let sightings = try eye.look(at: picture)
                seen.append((sightings, piece.start + time))
                if isForNaps { signs.look(at: picture, with: sightings, step: Self.step) }
            }
            if isForNaps { try await signs.listen(to: video) }
        } catch {
            print("\(camera.name): can't read all of \(piece.start): \(error)")
        }
        return (seen, isForNaps && !seen.isEmpty ? signs.signs : nil)
    }

    /// Trouble with naps never holds up anything else.
    private func note(_ signs: Signs, in naps: inout NapWatch?) async {
        do {
            guard let news = try naps?.add(signs, now: Int64(Date.now.timeIntervalSince1970 * 1000)) else { return }
            try await recorder.keep(news.naps, from: news.from, of: camera.name)
            guard let nap = news.woke, let child = camera.child else { return }
            let slept = Duration.milliseconds(nap.slept).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
            try await recorder.push(title: "\(child) is awake", text: "Slept \(slept)")
            print("\(camera.name): naps: push sent \(Date.now.formatted(.iso8601))")
        } catch {
            print("\(camera.name): naps: \(error)")
        }
    }
}
