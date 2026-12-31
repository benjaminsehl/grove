/// What this iPhone tells the house: whether it is home, and where it is while it is out but near.
struct Whereabouts: Codable, Equatable, Sendable {
    /// Farther out, the house only hears that the phone is out. It matches how near a heating plan looks for people on
    /// their way back. In metres.
    static let reach = 30_000.0
    /// How far the phone moves before it says so again. A heating plan needs to see it come at least 1 km closer at once.
    static let step = 1_500.0

    let isHome: Bool
    let spot: Spot?

    init(isHome: Bool, spot: Spot?, zone: HomeZone) {
        self.isHome = isHome
        self.spot = spot.flatMap { !isHome && zone.center.distance(to: $0) <= Self.reach ? $0 : nil }
    }

    /// Whether this is worth telling the house after what it heard last.
    func isNews(after last: Whereabouts?) -> Bool {
        guard let last, last.isHome == isHome else { return true }
        switch (last.spot, spot) {
        case (nil, nil): return false
        case (let old?, let new?): return old.distance(to: new) >= Self.step
        default: return true
        }
    }

    /// The message for Home Assistant's mobile app integration. The zones decide who is home, not the spot.
    var message: [String: JSONValue] {
        var data: [String: JSONValue] = ["in_zones": .strings(isHome ? ["zone.home"] : [])]
        if let spot {
            data["gps"] = .array([.number(spot.latitude), .number(spot.longitude)])
            data["gps_accuracy"] = .number(spot.accuracy)
        }
        return ["type": "update_location", "data": .object(data)]
    }
}
