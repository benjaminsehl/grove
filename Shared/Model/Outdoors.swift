/// The weather at the house.
struct Outdoors: Codable, Equatable, Sendable {
    /// What comes down from the sky.
    enum Falling: String, Codable, Sendable {
        case rain, heavyRain, snow
    }

    var degrees: Double?
    /// Nil until the forecast is known.
    var day: DayWeather?
    /// From 0 for a clear sky to 1.
    var clouds: Double?
    var falling: Falling?
    var isFoggy: Bool?
    /// Whether snow lies on the ground, as far as the weather of the last days tells.
    var isWhite: Bool?
}
