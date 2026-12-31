import Foundation

/// The weather that the windows of a room show.
struct RoomWeather: Equatable {
    /// How much clouds cover the sky, how thick the fog is, how much snow lies on the ground, and how bare the trees are.
    let outside: SIMD4<Float>
    /// How much snow and rain fall.
    let snow, rain: Float
    /// Whether the picture has to be drawn again and again.
    var isMoving: Bool { snow + rain > 0 }

    init(_ light: HouseLight, isMoving: Bool) {
        outside = [Float(light.clouds), light.isFoggy ? 1 : 0, light.mix.isWhite ? 1 : 0, light.isBare ? 1 : 0]
        snow = isMoving && light.falling == .snow ? 1 : 0
        rain = switch light.falling {
        case .heavyRain where isMoving: 1
        case .rain where isMoving: 0.5
        default: 0
        }
    }

    /// How much snow and rain fall, the time in seconds, and how bright the sky is. The time starts again once in a while,
    /// because large numbers would make the flakes jump.
    func falling(at time: TimeInterval, under sky: Float) -> SIMD4<Float> {
        [snow, rain, Float(time.truncatingRemainder(dividingBy: 600)), sky]
    }
}
