import Foundation

/// The house's own recorder, which runs on the Mac. `Recorder/README.md` says what it answers.
actor Recorder {
    /// How far back to look for what was noticed.
    private static let memory: TimeInterval = 30 * 24 * 3600
    /// A moment can still grow while someone stays, so the newest are read again.
    private static let unsettled: TimeInterval = 15 * 60
    /// How long the list of films stays good. The recorder makes a new one every ten minutes.
    private static let filmsAge: TimeInterval = 60
    /// The recorder keeps a full picture every few seconds.
    private static let pictureLength: TimeInterval = 4

    let address: URL
    private let web: RecorderWeb
    /// What the recorder calls each camera.
    private var names: [Camera.ID: String] = [:]
    private var events: [CameraEvent.ID: CameraEvent] = [:]
    private var lastAsked: Date?
    private var films: [Camera.ID: (list: [RecorderAnswer.Film], read: Date)] = [:]
    /// Previews and clips are only on the device while the app runs.
    private let folder: URL
    /// Oldest first.
    private var kept: [URL] = []
    private static let mostKept = 60

    init(address: URL, token: String) {
        self.address = address
        web = RecorderWeb(address: address, token: token)
        folder = FileManager.default.temporaryDirectory.appending(path: "Recorder", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: folder)
    }

    func recordings(of cameras: [Camera]) async throws -> Recordings {
        let recorded: [RecorderAnswer.Recorded] = try await web.get(web.address.appending(path: "cameras"))
        var recordings = Recordings()
        for camera in cameras {
            guard let match = RecorderAnswer.Recorded.match(for: camera, in: recorded, among: cameras) else { continue }
            names[camera.id] = match.name
            recordings.modes[camera.id] = match.recordingMode
            if match.child != nil { recordings.sleepers.insert(camera.id) }
            guard match.start > 0 else { continue }
            recordings.starts[camera.id] = Date(timeIntervalSince1970: match.start / 1000)
            if match.recordingMode == .live { recordings.ends[camera.id] = Date(timeIntervalSince1970: match.end / 1000) }
        }
        let now = Date.now
        let since = lastAsked.map { $0 - Self.unsettled } ?? now - Self.memory
        // A minute ahead, because the clocks can differ.
        let moments: [RecorderAnswer.Moment] = try await web.get(web.url("moments", during: DateInterval(start: since, end: now + 60)))
        lastAsked = now
        let ids = Dictionary(names.map { ($1, $0) }) { first, _ in first }
        for moment in moments {
            if let camera = ids[moment.camera] { events[moment.id] = moment.event(on: camera) }
        }
        // What was noticed goes when its video does.
        events = events.filter { _, event in
            guard let start = recordings.starts[event.camera] else { return false }
            return event.time.end > start
        }
        recordings.events = events.values.sorted { ($0.time.start, $0.id) < ($1.time.start, $1.id) }
        return recordings
    }

    func record(_ id: Camera.ID, as mode: RecordingMode) async throws {
        try await web.put(["mode": mode], to: web.address.appending(path: "\(try name(of: id))/mode"))
    }

    func video(from id: Camera.ID, during time: DateInterval) throws -> RecordedVideo {
        RecordedVideo(url: web.url("\(try name(of: id))/play.m3u8", during: time), headers: web.headers)
    }

    func clip(from id: Camera.ID, during time: DateInterval) async throws -> URL {
        let name = try name(of: id)
        let file = try place(for: "\(name)-\(Int(time.start.timeIntervalSince1970))-\(Int(time.duration)).mp4")
        guard let clip = try await web.download(web.url("\(name)/clip.mp4", during: time), to: file) else {
            throw HomeAssistantError.commandFailed("Nothing was recorded then.")
        }
        return clip.file
    }

    func naps(on id: Camera.ID, during time: DateInterval) async throws -> NapLog {
        let name = try name(of: id)
        let found: [RecorderAnswer.Sleep] = try await web.get(web.url("\(name)/naps", during: time))
        let timeline: RecorderAnswer.Timeline = try await web.get(web.url("\(name)/timeline", during: time))
        return NapLog(naps: found.map(\.nap), recorded: timeline.recorded)
    }

    func correct(_ nap: Nap?, on id: Camera.ID, to time: DateInterval?) async throws {
        try await web.put(NapCorrection(nap, to: time, at: .now), to: web.address.appending(path: "\(try name(of: id))/nap"))
    }

    /// The newest minutes have no film yet, so they come one picture at a time.
    func film(from id: Camera.ID, at date: Date) async throws -> PreviewFilm? {
        let name = try name(of: id)
        if let film = try await films(from: id, named: name).last(where: { $0.time.contains(date) }) {
            let file = try place(for: "\(name)-\(film.file.replacing("/", with: "-"))")
            if !FileManager.default.fileExists(atPath: file.path()) {
                guard try await web.download(web.address.appending(path: "\(name)/file/\(film.file)"), to: file) != nil else { return nil }
            }
            return PreviewFilm(time: film.time, file: file)
        }
        let file = try place(for: "\(name)-\(Int(date.timeIntervalSince1970 * 1000)).mp4")
        guard let picture = try await web.download(web.url("\(name)/picture.mp4", at: date), to: file) else { return nil }
        let start = min(picture.start ?? date, date)
        return PreviewFilm(time: DateInterval(start: start, end: max(date, start + Self.pictureLength)), file: file)
    }

    private func films(from id: Camera.ID, named name: String) async throws -> [RecorderAnswer.Film] {
        if let known = films[id], known.read > .now - Self.filmsAge { return known.list }
        let all = DateInterval(start: .now - Self.memory, end: .now)
        let list: [RecorderAnswer.Film] = try await web.get(web.url("\(name)/films", during: all))
        films[id] = (list, .now)
        return list
    }

    private func name(of id: Camera.ID) throws -> String {
        guard let name = names[id] else { throw HomeAssistantError.commandFailed("This camera isn’t recorded.") }
        return name
    }

    /// Where to put a file. The oldest one makes room for it.
    private func place(for name: String) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: name)
        kept.removeAll { $0 == file }
        kept.append(file)
        while kept.count > Self.mostKept { try? FileManager.default.removeItem(at: kept.removeFirst()) }
        return file
    }
}
