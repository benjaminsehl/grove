import AVFoundation
import Observation
import UIKit

/// A camera's video, asked for again whenever it stops.
///
/// It comes straight from the house if it can, a second or two behind. Otherwise it is Home Assistant's HLS video, which
/// starts late and runs further behind.
@MainActor
@Observable
final class LiveVideo {
    let player = AVPlayer()
    /// The video that comes straight from the house, while it is tried or shown.
    private(set) var direct: DirectVideo?
    /// Whether there is video to show. It can be waiting for more.
    private(set) var isShowing = false
    private(set) var isPlaying = false
    /// Whether the video comes with sound. Not every camera sends any.
    private(set) var offersSound = false
    /// Silent at first, so that looking at a camera doesn't stop the music.
    private(set) var hasSound = false

    /// The list and an open camera share a camera's video, so that it can start before the camera is opened.
    private static var all: [Camera.ID: LiveVideo] = [:]
    /// How many views want the video now.
    private var watchers = 0
    private var playing: (videos: [String], task: Task<Void, Never>)?

    /// Counts the viewings, so that one that ends late leaves the next one alone.
    private var viewing = 0

    private init() {
        player.isMuted = true
    }

    /// Tells the house that this app stops looking before iOS pauses or ends it. For a few seconds the house would otherwise
    /// count it as still watching, and whoever watches next then waits up to five seconds for a picture.
    private static let closesInTime: Void = {
        for moment in [UIApplication.didEnterBackgroundNotification, UIApplication.willTerminateNotification] {
            // Without a queue it runs before iOS goes on, which is the last chance.
            NotificationCenter.default.addObserver(forName: moment, object: nil, queue: nil) { _ in
                MainActor.assumeIsolated(leaveAll)
            }
        }
    }()

    private static func leaveAll() {
        for video in all.values { video.leave() }
    }

    static func of(_ camera: Camera.ID) -> LiveVideo {
        _ = closesInTime
        if let video = all[camera] { return video }
        let video = LiveVideo()
        all[camera] = video
        return video
    }

    /// Keeps the video playing until cancelled. It plays on for a moment, for a view that wants it next.
    func watch(_ camera: Camera, from cameras: CameraPictures) async {
        watchers += 1
        if playing?.videos != camera.videos {
            stop()
            playing = (camera.videos, Task { await play(camera, from: cameras) })
        }
        while !Task.isCancelled { try? await Task.sleep(for: .seconds(60)) }
        watchers -= 1
        // An app in the background may be paused before the moment is over, and would come back to a dead connection.
        guard UIApplication.shared.applicationState != .background else { return stop() }
        Task {
            try? await Task.sleep(for: .seconds(3))
            if watchers == 0 { stop() }
        }
    }

    private func stop() {
        playing?.task.cancel()
        playing = nil
    }

    /// Stops at once, instead of when the cancelled task gets its turn.
    private func leave() {
        stop()
        direct?.close()
    }

    /// Plays until cancelled.
    private func play(_ camera: Camera, from cameras: CameraPictures) async {
        viewing += 1
        let mine = viewing
        listen(hasSound)
        while !Task.isCancelled {
            // Direct video that worked is worth another try before the slower kind.
            if await !playDirectly(camera, from: cameras) { await playSlowly(camera, from: cameras) }
            guard mine == viewing else { return }
            show(false, isPlaying: false, offersSound: false)
            try? await Task.sleep(for: .seconds(2))
        }
        guard mine == viewing else { return }
        player.replaceCurrentItem(with: nil)
        if hasSound { DirectVideo.sound.turn(on: false) }
    }

    /// Turns the sound on or off. With sound, it plays even when the phone is set to silent.
    func listen(_ hasSound: Bool) {
        self.hasSound = hasSound
        try? AVAudioSession.sharedInstance().setCategory(hasSound ? .playback : .ambient)
        player.isMuted = !hasSound
        direct?.isAudible = hasSound
        DirectVideo.sound.turn(on: hasSound)
    }

    /// For when nobody looks at the camera any more. Does nothing without sound, which another camera may have by now.
    func silence() {
        guard hasSound else { return }
        listen(false)
        player.pause()
        // Lets music that the sound interrupted go on.
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Tries each of the camera's videos. Returns whether there was any.
    private func playDirectly(_ camera: Camera, from cameras: CameraPictures) async -> Bool {
        for video in camera.videos {
            // Now and then a start gets no picture at all, and the best video is worth asking for twice.
            for isBriefTry in video == camera.videos.first ? [true, false] : [false] where !Task.isCancelled {
                guard let direct = DirectVideo(isBriefTry: isBriefTry) else { return false }
                defer { direct.close() }
                if await play(direct, asking: { try await cameras.direct(video, for: $0) }) { return true }
                if direct.isUnreachable { return false }
                guard direct.isStuck else { break }
            }
        }
        return false
    }

    /// Plays Home Assistant's HLS video.
    private func playSlowly(_ camera: Camera, from cameras: CameraPictures) async {
        for video in camera.videos where !Task.isCancelled {
            if let url = try? await cameras.url(of: video), await play(url) { return }
        }
    }

    private func play(_ direct: DirectVideo, asking ask: @escaping DirectVideo.Ask) async -> Bool {
        direct.isAudible = hasSound
        self.direct = direct
        let connection = Task { await direct.connect(ask) }
        let sound = Task { await direct.followSound() }
        defer {
            connection.cancel()
            sound.cancel()
            if self.direct === direct { self.direct = nil }
        }
        // The house first has to reach the camera, and then wait for a whole picture. With sound that can take twelve seconds.
        // The picture can stop for two seconds with nothing wrong, and starting again would take longer than waiting.
        let patience = VideoPatience(start: .seconds(15), gap: .seconds(15))
        return await follow(patience, hasSound: { direct.hasSound }, look: { direct.look() })
    }

    /// Tries again for a while, because after a quiet time Home Assistant can refuse at first. Returns whether it played.
    private func play(_ url: URL) async -> Bool {
        let deadline = ContinuousClock.now + .seconds(45)
        repeat {
            await Self.wait(for: url, until: deadline)
            guard !Task.isCancelled else { return false }
            let item = AVPlayerItem(url: url)
            // After a gap it skips ahead, so that live stays live.
            item.automaticallyPreservesTimeOffsetFromLive = true
            player.replaceCurrentItem(with: item)
            player.play()
            let patience = VideoPatience(start: .seconds(30), gap: .seconds(25))
            if await follow(patience, hasSound: { Self.hasSound(item) }, look: { look(at: item) }) { return true }
            try? await Task.sleep(for: .seconds(1))
        } while !Task.isCancelled && ContinuousClock.now < deadline
        return false
    }

    /// Home Assistant only answers once it has a few pieces of video, which can take twenty seconds. The player might not wait
    /// that long, so this does it first.
    private static func wait(for url: URL, until deadline: ContinuousClock.Instant) async {
        guard !url.isFileURL else { return }
        let request = URLRequest(url: url, timeoutInterval: 40)
        while !Task.isCancelled, ContinuousClock.now < deadline {
            let answer = try? await URLSession.shared.data(for: request).1 as? HTTPURLResponse
            if answer?.statusCode == 200 { return }
            try? await Task.sleep(for: .seconds(1))
        }
    }

    /// Shows how the video does until it is over. Returns whether it played.
    private func follow(_ patience: VideoPatience, hasSound: () -> Bool, look: () -> VideoPatience.Look) async -> Bool {
        var patience = patience
        var step = Duration.zero
        while !Task.isCancelled {
            let now = look()
            if patience.isOver(now, after: step) { break }
            show(patience.hasPlayed, isPlaying: now == .playing, offersSound: hasSound())
            // The first picture should show as soon as it is there.
            step = patience.hasPlayed ? .milliseconds(300) : .milliseconds(50)
            try? await Task.sleep(for: step)
        }
        return patience.hasPlayed
    }

    /// Only real changes reach the screen, because this runs several times a second.
    private func show(_ isShowing: Bool, isPlaying: Bool, offersSound: Bool) {
        if self.isShowing != isShowing { self.isShowing = isShowing }
        if self.isPlaying != isPlaying { self.isPlaying = isPlaying }
        if self.offersSound != offersSound { self.offersSound = offersSound }
    }

    private static func hasSound(_ item: AVPlayerItem) -> Bool {
        item.tracks.contains { $0.assetTrack?.mediaType == .audio }
    }

    private func look(at item: AVPlayerItem) -> VideoPatience.Look {
        if item.status == .failed { return .failed }
        switch player.timeControlStatus {
        case .playing: return .playing
        case .paused: return .stopped
        case .waitingToPlayAtSpecifiedRate:
            // The player would rather collect more first, which takes ten seconds for every piece.
            if item.status == .readyToPlay, !item.isPlaybackBufferEmpty { player.playImmediately(atRate: 1) }
            return .waiting
        @unknown default: return .waiting
        }
    }
}
