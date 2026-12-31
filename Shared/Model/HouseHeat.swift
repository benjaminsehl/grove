import Foundation

/// How the main heating warms the house, and how the house loses that again, by the numbers in `fit`.
struct HouseHeat: Equatable, Sendable {
    static let step: TimeInterval = 5 * 60
    private static let hours = step / 3600

    /// What makes one house different from another. The speeds are in degrees an hour.
    struct Fit: Sendable {
        /// Minutes until the radiators follow the boiler.
        let lag: Double
        /// From hot radiators to the air.
        let radiators: Double
        /// For each degree between the air and the walls.
        let airToWalls: Double
        /// For each degree between the air and outside.
        let airToOutside: Double
        /// What people and machines add.
        let always: Double
        let sun: Double
        /// How fast the walls follow the air.
        let wallsToAir: Double
        /// How fast the walls lose heat outside.
        let wallsToOutside: Double
    }

    private(set) var air: Double
    /// From 0 for cold radiators to 1.
    private var radiators = 0.3
    /// The walls hold heat for days. They can't be measured, so they are worked out from how the air behaves.
    private var walls: Double

    init(air: Double) {
        self.air = air
        walls = air - 2.5
    }

    /// Goes one step further in time.
    mutating func advance(isHeating: Bool, outside: Double, sun: Double) {
        let fit = Self.fit
        radiators += Self.step / 60 / fit.lag * ((isHeating ? 1 : 0) - radiators)
        air += Self.hours * (
            fit.radiators * radiators - fit.airToWalls * (air - walls) - fit.airToOutside * (air - outside)
                + fit.always + fit.sun * sun
        )
        walls += Self.hours * (fit.wallsToAir * (air - walls) - fit.wallsToOutside * (walls - outside))
    }

    /// Learns from a measurement where it was wrong.
    mutating func correct(to measured: Double) {
        let miss = measured - air
        air += 0.6 * miss
        walls += 0.12 * miss
    }

    /// The house as it is after everything that was measured. Nil without news, or with too little to go by.
    init?(after readings: [TemperatureReading], outside: OutsideHours, until now: Date) {
        guard let start = readings.firstIndex(where: { $0.degrees != nil }), let first = readings[start].degrees,
              now.timeIntervalSince(readings[start].time) >= Self.enough
        else { return nil }
        self.init(air: first)
        var next = start
        var latest = readings[start]
        for time in stride(from: readings[start].time, through: now, by: Self.step) {
            while next < readings.count, readings[next].time <= time {
                latest = readings[next]
                next += 1
            }
            guard let hour = outside.hour(at: time) else { return nil }
            advance(isHeating: latest.isHeating, outside: hour.degrees, sun: outside.sun(at: time))
            if let degrees = latest.degrees { correct(to: degrees) }
        }
        guard let degrees = latest.degrees else { return nil }
        air = degrees
    }

    private static let enough: TimeInterval = 12 * 3600
}
