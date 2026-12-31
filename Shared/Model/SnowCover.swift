import Foundation

/// Works out from the weather of the last days whether snow lies on the ground, because no weather service that Home
/// Assistant knows says so.
enum SnowCover {
    /// The weather from a moment until the next one.
    struct Spell: Equatable, Sendable {
        let start: Date
        let falling: Outdoors.Falling?
        let degrees: Double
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
