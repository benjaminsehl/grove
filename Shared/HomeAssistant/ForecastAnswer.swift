import Foundation

/// What `weather.get_forecasts` answers, by weather entity.
struct ForecastAnswer: Decodable, Sendable {
    struct Forecast: Decodable, Sendable {
        let forecast: [Entry]
    }

    /// A day, or an hour when those were asked for.
    struct Entry: Decodable, Sendable {
        let temperature: Double
        let templow: Double?
        let datetime: String?
        let cloud_coverage: Double?

        var weather: DayWeather { DayWeather(high: temperature, low: templow ?? temperature) }

        var hour: OutsideHours.Hour? {
            datetime.flatMap(Date.init(homeAssistantText:)).map {
                OutsideHours.Hour(time: $0, degrees: temperature, clouds: (cloud_coverage ?? 60) / 100)
            }
        }
    }

    let response: [String: Forecast]
}
