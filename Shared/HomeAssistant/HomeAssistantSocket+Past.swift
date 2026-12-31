import Foundation

extension HomeAssistantSocket {
    /// Every state that something had since then, oldest first.
    func past(of id: String, since start: Date) async throws -> [PastState] {
        let past: [String: [PastState]] = try await fetch([
            "type": "history/history_during_period", "start_time": .string(start.ISO8601Format()),
            // Temperatures are attributes, so changes that leave the state alone matter too.
            "entity_ids": .strings([id]), "significant_changes_only": .bool(false),
        ])
        return past[id] ?? []
    }

    /// What the weather will be, "daily" or "hourly".
    func forecast(_ kind: String, at weather: String) async throws -> [ForecastAnswer.Entry] {
        let answer: ForecastAnswer = try await fetch([
            "type": "call_service", "domain": "weather", "service": "get_forecasts",
            "service_data": .object(["type": .string(kind)]), "target": .object(["entity_id": .string(weather)]),
            "return_response": .bool(true),
        ])
        return answer.response[weather]?.forecast ?? []
    }

    func today(at weather: String) async throws -> DayWeather? {
        do {
            return try await forecast("daily", at: weather).first?.weather
        } catch is DecodingError {
            return nil
        } catch HomeAssistantError.commandFailed {
            return nil
        }
    }

    /// Whether snow lies outside. Nil when Home Assistant keeps no history.
    func isWhite(by weather: String) async throws -> Bool? {
        do {
            let spells = try await past(of: weather, since: .now - SnowCover.memory).compactMap(\.spell)
            return spells.isEmpty ? nil : SnowCover.lies(after: spells, at: .now)
        } catch is DecodingError {
            return nil
        } catch HomeAssistantError.commandFailed {
            return nil
        }
    }
}
