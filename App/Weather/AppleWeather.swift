import CoreLocation
import Observation
import WeatherKit

/// The weather at the house from Apple, which knows better than Home Assistant when rain or snow starts, and how much
/// snow fell. Home Assistant's weather stays for whenever this one isn't there.
@MainActor
@Observable
final class AppleWeather {
    private(set) var outdoors: Outdoors?
    /// What Apple wants shown with its weather.
    private(set) var attribution: WeatherAttribution?

    /// How far back snow matters.
    private static let memory: TimeInterval = 9 * 24 * 60 * 60
    /// Weather older than this isn't today's any more.
    private static let shelfLife: TimeInterval = 60 * 60

    /// Reads the weather every ten minutes until cancelled.
    func follow(_ store: HouseStore) async {
        outdoors = nil
        var place: HousePlace?, last = Date.distantPast
        while !Task.isCancelled {
            if place == nil { place = try? await store.place() }
            if let place, let latest = try? await read(at: place) {
                (outdoors, last) = (latest, .now)
                if attribution == nil { attribution = try? await WeatherService.shared.attribution }
            } else if Date.now.timeIntervalSince(last) > Self.shelfLife {
                outdoors = nil
            }
            try? await Task.sleep(for: .seconds(place == nil ? 30 : 600))
        }
    }

    private func read(at place: HousePlace) async throws -> Outdoors {
        let now = Date.now
        let (current, past) = try await WeatherService.shared.weather(
            for: CLLocation(latitude: place.latitude, longitude: place.longitude),
            including: .current, .hourly(startDate: now - Self.memory, endDate: now)
        )
        return Outdoors(current, after: past.forecast.filter { $0.date <= now })
    }
}

private extension Outdoors {
    init(_ now: CurrentWeather, after hours: [HourWeather]) {
        let falling = Falling(now.condition, isWet: now.precipitationIntensity.value > 0)
        self.init(
            degrees: now.temperature.converted(to: .celsius).value, clouds: now.cloudCover, falling: falling,
            isFoggy: now.condition == .foggy || falling == nil && now.visibility.converted(to: .kilometers).value < 1,
            isWhite: hours.isEmpty ? nil : SnowCover.lies(after: hours.map(SnowCover.Hour.init))
        )
    }
}

extension Outdoors.Falling {
    /// - Parameter isWet: whether something falls right now. Thunder can come without rain.
    init?(_ condition: WeatherCondition, isWet: Bool) {
        switch condition {
        case .blizzard, .flurries, .heavySnow, .sleet, .snow, .sunFlurries, .wintryMix: self = .snow
        case .drizzle, .freezingDrizzle, .freezingRain, .hail, .rain, .sunShowers: self = .rain
        case .heavyRain, .hurricane, .tropicalStorm: self = .heavyRain
        case .isolatedThunderstorms, .scatteredThunderstorms, .strongStorms, .thunderstorms:
            guard isWet else { return nil }
            self = .heavyRain
        default: return nil
        }
    }
}

private extension SnowCover.Hour {
    init(_ hour: HourWeather) {
        let isRain = hour.precipitation == .rain || hour.precipitation == .mixed
        self.init(
            snow: hour.snowfallAmount.converted(to: .centimeters).value,
            rain: isRain ? hour.precipitationAmount.converted(to: .millimeters).value : 0,
            degrees: hour.temperature.converted(to: .celsius).value
        )
    }
}
