/// The circle around the house that counts as home, from Home Assistant.
struct HomeZone: Codable, Equatable, Sendable {
    /// iOS can't tell reliably that a phone left a smaller circle.
    static let smallestRadius = 150.0

    let center: Spot
    let radius: Double

    init(center: Spot, radius: Double) {
        self.center = center
        self.radius = max(radius, Self.smallestRadius)
    }

    init?(attributes: [String: JSONValue]) {
        guard let latitude = attributes["latitude"]?.number, let longitude = attributes["longitude"]?.number else { return nil }
        self.init(center: Spot(latitude: latitude, longitude: longitude), radius: attributes["radius"]?.number ?? 0)
    }

    /// Whether a spot is home, or nil when it is too vague to say.
    func contains(_ spot: Spot) -> Bool? {
        let distance = center.distance(to: spot)
        if distance + spot.accuracy <= radius { return true }
        return distance - spot.accuracy > radius ? false : nil
    }
}
