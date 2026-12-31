import Observation

/// The favorites, theatre scenes and games as the screens see them.
@MainActor
@Observable
final class MediaShelf {
    private(set) var settings = MediaSettings()
    /// Home Assistant lets only administrators change what everyone shares.
    private(set) var canEdit = false
    /// What is installed on the console.
    private(set) var games: [Game] = []
    private let service: any HouseService

    init(service: any HouseService) {
        self.service = service
    }

    /// Keeps what it had when the house doesn't answer.
    func load() async {
        if let latest = try? await service.mediaSettings() { settings = latest }
        if let allowed = try? await service.canEditMediaSettings() { canEdit = allowed }
    }

    /// A console lists its games even while it is off. Keeps what it had when that fails.
    func loadGames(on console: MediaPlayer.ID) async {
        if let latest = try? await service.games(on: console) { games = latest }
    }

    /// Changes the newest settings, so an edit made on another phone isn't lost.
    func change(_ edit: (inout MediaSettings) -> Void) async throws {
        var latest = try await service.mediaSettings()
        edit(&latest)
        try await service.save(latest)
        settings = latest
    }
}
