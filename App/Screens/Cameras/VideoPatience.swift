/// Decides, from regular looks at a video, when it is time to ask the house for it again.
struct VideoPatience {
    enum Look {
        case playing, waiting, stopped, failed
    }

    /// How long the video may take to start.
    let start: Duration
    /// How long it may then stop for.
    let gap: Duration
    private(set) var hasPlayed = false
    private var waited = Duration.zero

    init(start: Duration, gap: Duration) {
        self.start = start
        self.gap = gap
    }

    /// Returns whether the video is over.
    mutating func isOver(_ look: Look, after time: Duration) -> Bool {
        switch look {
        case .playing:
            hasPlayed = true
            waited = .zero
            return false
        case .failed: return true
        // Every video is stopped for a moment before it starts.
        case .stopped where hasPlayed: return true
        case .stopped, .waiting:
            waited += time
            return waited > (hasPlayed ? gap : start)
        }
    }
}
