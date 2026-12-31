import ExtensionFoundation
import NowPlaying

/// Lets the system show what plays in the house, and wakes up for its buttons even while the app is closed.
@main
nonisolated struct PlayingExtension: RemoteMediaSessionExtension {
    @MainActor var configuration: RemoteMediaSessionExtensionConfiguration<Self> {
        RemoteMediaSessionExtensionConfiguration(extension: self)
    }

    @MainActor func session(_ card: PlayingCard) async throws -> PlayingSession { PlayingSession(card) }
}
