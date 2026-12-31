import Foundation

/// A place on the map, and how far off it may be, in metres.
struct Spot: Codable, Equatable, Sendable {
    let latitude: Double
    let longitude: Double
    var accuracy = 0.0

    /// The distance in metres, on a round Earth. That is close enough for a drive home.
    func distance(to other: Spot) -> Double {
        let radians = Double.pi / 180
        let north = (other.latitude - latitude) * radians, east = (other.longitude - longitude) * radians
        let half = pow(sin(north / 2), 2) + cos(latitude * radians) * cos(other.latitude * radians) * pow(sin(east / 2), 2)
        return 2 * 6_371_000 * asin(min(1, sqrt(half)))
    }
}
