import AVFoundation
import NowPlaying

/// Hands the system what plays in the house, and takes it back when nothing does.
@available(iOS 27.0, *)
@MainActor
final class PlayingPublisher {
    private var session: RemoteMediaSession<PlayingCard>?
    private var latest: PlayingCard?
    private var work: Task<Void, Never>?

    /// Changes come faster than the system takes them, so only the latest counts.
    func show(_ card: PlayingCard?) {
        latest = card
        guard work == nil else { return }
        work = Task {
            var isDone = false
            while !isDone {
                let card = latest
                await publish(card)
                isDone = latest == card
            }
            work = nil
        }
    }

    /// The card stays while it is paused, but something that was paused long ago doesn't bring one up.
    private func publish(_ card: PlayingCard?) async {
        // One from before the app was last closed goes on.
        if session == nil { session = try? await RemoteMediaSession<PlayingCard>.sessions().first }
        guard let card else {
            try? await session?.end()
            session = nil
            return
        }
        do {
            if let session {
                try await session.update(card)
            } else if card.player.state == .playing {
                try await start(card)
            }
        } catch {
            session = nil
        }
    }

    private func start(_ card: PlayingCard) async throws {
        let session = try await RemoteMediaSession.start(attributes: card)
        self.session = session
        // Whatever this phone plays itself keeps its place.
        if !AVAudioSession.sharedInstance().isOtherAudioPlaying { try await session.requestToBecomeSystemPrimary() }
    }
}
