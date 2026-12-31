import AVFoundation
import Observation

/// The moment that the cameras show: now, or some time ago. From there recorded video plays on until it is live again.
@MainActor
@Observable
final class PastVideo {
    /// The list and an open camera are at the same moment.
    static let shared = PastVideo()

    let player = AVPlayer()
    /// The moment on screen, or nil while the cameras are live.
    private(set) var position: Date?
    /// Whether the player has a picture. Until then the previews show.
    private(set) var isShowing = false
    private(set) var isPaused = false
    /// Whether a finger goes through the day now.
    private(set) var isScrubbing = false
    /// Whether nothing was recorded at that moment.
    private(set) var isMissing = false
    /// Whether the Cameras tab is on screen, where every camera is at the same moment.
    @ObservationIgnored var isInTab = false
    /// Changes with every choice, also when it is the same moment again.
    private(set) var choice = 0

    /// The recorder is this far behind.
    private static let newest: TimeInterval = 10
    /// How much to ask for at once.
    private static let stretch: TimeInterval = 1800

    init() {
        player.isMuted = true
    }

    /// Goes to a moment and plays from there, or back to live video when it is as good as now.
    func show(_ date: Date?) {
        position = date.flatMap { $0 < .now - Self.newest ? $0 : nil }
        if position == nil { PastPictures.shared.clear() }
        isScrubbing = false
        isPaused = false
        restart()
    }

    /// Follows a finger, with previews only.
    func scrub(to date: Date) {
        if !isScrubbing { restart() }
        isScrubbing = true
        position = date
    }

    func pause(_ isPaused: Bool) {
        self.isPaused = isPaused
        if isPaused { player.pause() } else { player.play() }
    }

    private func restart() {
        choice += 1
        isShowing = false
        isMissing = false
        player.replaceCurrentItem(with: nil)
    }

    /// Plays a camera from the chosen moment until cancelled or live.
    func play(_ camera: Camera.ID, from history: CameraHistory) async {
        guard !isScrubbing, position != nil else { return }
        isShowing = false
        isMissing = false
        defer { if Task.isCancelled { player.pause() } }
        // Someone going from event to event only wants the last one.
        try? await Task.sleep(for: .milliseconds(250))
        while !Task.isCancelled, let start = position {
            let time = DateInterval(start: start, end: max(.now, start + 1)).first(Self.stretch)
            guard let video = try? await history.video(from: camera, during: time), !Task.isCancelled else { break }
            guard await play(video, from: start) else { break }
            // The next stretch goes on where this one ended.
            if !Task.isCancelled, let position, position > .now - 2 * Self.newest || position <= start { return show(nil) }
        }
        if !Task.isCancelled, position != nil { isMissing = true }
    }

    /// Moves on from the chosen moment without a video, for previews alone, until cancelled or live.
    func playPreviews() async {
        guard !isScrubbing else { return }
        while let shown = position {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            if !isPaused { position = shown + 1 }
            if shown > .now - Self.newest { return show(nil) }
        }
    }

    /// Returns once it is over, and whether it could be played.
    private func play(_ video: RecordedVideo, from start: Date) async -> Bool {
        // The only way to send the token along, also for each part of the video.
        let asset = AVURLAsset(url: video.url, options: ["AVURLAssetHTTPHeaderFieldsKey": video.headers])
        let item = AVPlayerItem(asset: asset)
        player.replaceCurrentItem(with: item)
        while !Task.isCancelled {
            if item.status == .failed { return false }
            if item.status == .readyToPlay {
                isShowing = true
                let time = item.currentTime().seconds, length = item.duration.seconds
                // The recorder says when each part was. The demo's videos don't know.
                if let date = item.currentDate() ?? (time.isFinite ? start + time : nil) { position = date }
                if length.isFinite, time >= length - 0.05 { return true }
            }
            // Also after the app was in the background, which stops it.
            if !isPaused, player.timeControlStatus == .paused { player.play() }
            try? await Task.sleep(for: .milliseconds(200))
        }
        return true
    }
}

private extension DateInterval {
    func first(_ longest: TimeInterval) -> DateInterval { DateInterval(start: start, duration: min(duration, longest)) }
}
