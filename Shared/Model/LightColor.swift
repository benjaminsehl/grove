/// The colours a light can be set to: four whites, and two for fun.
enum LightColor: String, CaseIterable, Codable, Identifiable, Sendable {
    case candle, warm, neutral, daylight, red, violet

    var id: Self { self }
    var name: String { rawValue.capitalized }
}
