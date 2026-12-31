import Foundation

extension SongProgress {
    init?(_ entity: EntityState) {
        guard let duration = entity.attributes["media_duration"]?.number, duration > 0,
              let position = entity.attributes["media_position"]?.number,
              let reported = entity.attributes["media_position_updated_at"]?.string.flatMap(Date.init(homeAssistantText:))
        else { return nil }
        self.init(duration: duration, position: position, reported: reported)
    }
}
