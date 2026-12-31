import Foundation

/// Works out from the weather of the last days whether snow lies on the ground, because no weather service says so.
enum SnowCover {
    /// The weather from a moment until the next one.
    struct Spell: Equatable, Sendable {
        let start: Date
        let falling: Outdoors.Falling?
        let degrees: Double
    }

    /// An hour of weather from a service that measures what falls: snow in centimetres, rain in millimetres.
    struct Hour: Equatable, Sendable {
        let snow, rain, degrees: Double
    }

    /// How far back to look. Snow older than this has mostly gone, and Home Assistant doesn't keep more by itself.
    static let memory: TimeInterval = 10 * 24 * 60 * 60

    /// Depths are in hours of snowfall.
    private static let enoughToSee = 2.0, most = 30.0

    static func lies(after spells: [Spell], at now: Date) -> Bool {
        let spells = spells.sorted { $0.start < $1.start }
        let ends = spells.dropFirst().map(\.start) + [now]
        let depth = zip(spells, ends).reduce(0.0) { depth, spell in
            let hours = max(spell.1.timeIntervalSince(spell.0.start) / 3600, 0)
            return min(max(depth + change(in: spell.0) * hours, 0), most)
        }
        return depth >= enoughToSee
    }

    /// The same from measured hours, oldest first. Here depths are in centimetres.
    static func lies(after hours: [Hour]) -> Bool {
        let depth = hours.reduce(0.0) { depth, hour in
            // A mild day takes a few centimetres of snow, and rain takes more.
            let melt = max(hour.degrees, 0) * 0.12 + hour.rain * 0.2
            return min(max(depth + hour.snow - melt, 0), 40)
        }
        return depth >= 1
    }

    /// How much an hour adds. Warm air melts snow, and rain does so faster.
    private static func change(in spell: Spell) -> Double {
        let melt = max(spell.degrees, 0) * 0.15
        return switch spell.falling {
        case .snow: (spell.degrees > 1.5 ? 0.3 : 1) - melt
        case .rain: -0.5 - melt
        case .heavyRain: -1 - melt
        case nil: -melt
        }
    }
}
