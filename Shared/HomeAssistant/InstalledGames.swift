import Foundation

/// What Home Assistant answers when asked for the games on a console.
struct InstalledGames: Decodable {
    private struct Item: Decodable {
        let title: String
        let media_content_id: String
        let can_play: Bool
        let thumbnail: String?
    }

    private let children: [Item]?

    var games: [Game] {
        (children ?? []).filter(\.can_play).map {
            Game(id: $0.media_content_id, name: $0.title, cover: $0.thumbnail.flatMap { URL(string: $0) })
        }
    }

    static func request(for console: MediaPlayer.ID) -> HomeAssistantSocket.Command {
        [
            "type": "media_player/browse_media", "entity_id": .string(console),
            "media_content_type": "game", "media_content_id": "Game",
        ]
    }
}
