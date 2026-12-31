import SwiftUI

/// How far along the song or film is. It moves by itself between reports from the speaker, and by dragging it.
struct SongProgressBar: View {
    let progress: SongProgress
    let isPlaying: Bool
    let onSeek: (Double) -> Void
    /// Where the finger is, in seconds.
    @State private var draft: Double?
    /// Where the song was moved to, until the speaker says where it is.
    @State private var moved: SongProgress?
    @State private var width: CGFloat = 1

    var body: some View {
        TimelineView(.periodic(from: progress.reported, by: 1)) { timeline in
            let elapsed = draft ?? (moved ?? progress).elapsed(at: timeline.date, isPlaying: isPlaying)
            VStack(spacing: 2) {
                slider(elapsed)
                HStack {
                    Text(clock(elapsed))
                    Spacer()
                    Text(clock(progress.duration))
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            }
        }
        .onChange(of: progress) { moved = nil }
    }

    /// Without a thumb, a slider takes every touch on it, so the page wouldn't scroll from here. It is only drawn, and
    /// moved by VoiceOver. Fingers get a drag of their own.
    private func slider(_ elapsed: Double) -> some View {
        Slider(value: Binding { elapsed } set: { draft = $0 }, in: 0...progress.duration) {
            Text("Song position")
        } onEditingChanged: { isEditing in
            if !isEditing { seek() }
        }
        .sliderThumbVisibility(.hidden)
        .tint(.primary)
        .accessibilityValue("\(clock(elapsed)) of \(clock(progress.duration))")
        .allowsHitTesting(false)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = max($0, 1) }
        .overlay {
            Color.clear.contentShape(.rect).gesture(SidewaysDrag { distance in
                let second = (draft ?? elapsed) + distance / width * progress.duration
                draft = min(max(second, 0), progress.duration)
            } onEnd: { isDone in
                if isDone { seek() } else { draft = nil }
            })
        }
    }

    private func seek() {
        guard let draft else { return }
        moved = SongProgress(duration: progress.duration, position: draft, reported: .now)
        self.draft = nil
        onSeek(draft)
    }

    private func clock(_ seconds: Double) -> String {
        Duration.seconds(seconds).formatted(.time(pattern: progress.duration < 3600 ? .minuteSecond : .hourMinuteSecond))
    }
}
