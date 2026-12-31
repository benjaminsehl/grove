import Foundation
import NowPlaying
import Observation

/// The card as the system draws it, and its buttons.
@MainActor
@Observable
final class PlayingSession: RemoteMediaSessionRepresentable {
    nonisolated let id: String
    private var card: PlayingCard
    @ObservationIgnored private let house = PlayingHouse()
    /// The volume moves faster than the house can follow, so only the latest is sent.
    @ObservationIgnored private var isVolumeWaiting = false
    @ObservationIgnored private var isSendingVolume = false

    init(_ card: PlayingCard) {
        id = card.id
        self.card = card
    }

    func update(_ card: PlayingCard) { self.card = card }

    var content: (any MediaContentRepresentable)? {
        let player = card.player
        let id = player.content ?? player.pictureTitle
        let duration = player.progress.map { MediaDuration.finite($0.duration) }
        if card.isFilm {
            return MovieContent(id: id, title: player.pictureTitle, duration: duration, artwork: artwork)
        }
        return MusicContent(
            id: id, songTitle: player.title ?? "", artistName: player.artist ?? "", albumName: "", type: .audio,
            duration: duration, artwork: artwork
        )
    }

    var playbackSnapshot: MediaPlaybackSnapshot? {
        MediaPlaybackSnapshot(
            state: card.player.state == .playing ? .playing(rate: 1) : .paused, defaultPlaybackRate: 1,
            elapsedTime: card.player.progress?.position, timestamp: card.player.progress?.reported
        )
    }

    var devices: [MediaDevice] {
        let volume = card.volume.map { volume in
            MediaDevice.Capability.absoluteVolume(Float(volume)) { [weak self] in try await self?.setVolume(to: Double($0)) }
        }
        return [MediaDevice(id: card.player.id, name: card.place, type: deviceType, capabilities: [volume].compactMap { $0 })]
    }

    private var deviceType: MediaDevice.DeviceType {
        guard #available(iOS 27.2, *) else { return card.isFilm ? .tv : .speaker }
        return card.isFilm ? .tvAndSpeaker : card.levels.count > 1 ? .speakerGroup : .speaker
    }

    var commands: [MediaCommand] {
        let player = card.player
        let playing: [MediaCommand] = [
            .play { [weak self] in try await self?.send(.setMedia(player.id, .playing(true))) },
            .pause { [weak self] in try await self?.send(.setMedia(player.id, .playing(false))) },
        ]
        let seeking: [MediaCommand] = player.progress == nil ? [] : [
            .seekToPosition { [weak self] in try await self?.send(.seek(player.id, to: $0)) },
        ]
        return playing + skipping + seeking
    }

    /// A film goes ten seconds back or ahead, music to another song.
    private var skipping: [MediaCommand] {
        let player = card.player
        guard card.isFilm else {
            return [
                .previous { [weak self] in try await self?.send(.previous(player.id)) },
                .next { [weak self] in try await self?.send(.next(player.id)) },
            ]
        }
        guard let remote = player.remote, let system = player.system else { return [] }
        return [
            .skipBackward(preferredIntervals: [10]) { [weak self] _ in try await self?.send(.press(.skipBack, on: remote, system)) },
            .skipForward(preferredIntervals: [10]) { [weak self] _ in try await self?.send(.press(.skipForward, on: remote, system)) },
        ]
    }

    private var artwork: Artwork? {
        guard let url = card.player.artwork else { return nil }
        let house = house
        return Artwork(id: url.absoluteString) { _ in try ArtworkRepresentation(data: await house.picture(at: url)) }
    }

    /// Shows the change at once, then what the house makes of it.
    private func send(_ command: HouseCommand) async throws {
        let before = card
        card.expect(command)
        do {
            card.player = try await house.perform([command], reading: card.player)
        } catch {
            card = before
            throw error
        }
    }

    private func setVolume(to volume: Double) async throws {
        card.setVolume(to: volume)
        isVolumeWaiting = true
        guard !isSendingVolume else { return }
        isSendingVolume = true
        defer { isSendingVolume = false }
        while isVolumeWaiting {
            isVolumeWaiting = false
            try await house.perform(card.levels.map { .setMedia($0.id, .volume($0.volume)) })
        }
    }
}
