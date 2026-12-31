import Foundation

/// The light around the house at a moment: where the sun stands, what color it and the sky have, and what falls.
struct HouseLight: Hashable, Sendable {
    /// How much of the sky and of each sun goes into the pictures of the house, as red, green and blue. The pictures know the
    /// sun in the east, the south and the west.
    struct Mix: Hashable, Sendable {
        var sky, morning, noon, evening: SIMD3<Float>
        /// Whether snow lies outside.
        var isWhite: Bool
    }

    var mix: Mix
    /// How much of the night there is, from 0 to 1.
    var darkness: Double
    var clouds: Double
    var falling: Outdoors.Falling?
    var isFoggy: Bool
    /// How red the sky is, from 0 to 1. A sky full of clouds never is.
    var redness: Double
    /// Whether the trees have no leaves.
    var isBare: Bool

    /// Dark colors for the pages start while the sun goes down.
    var isDark: Bool { darkness > 0.08 }

    /// The daylight that comes in through a window, next to that of a clear noon.
    var indoors: SIMD3<Float> {
        // The rooms were drawn at noon. The sun itself only reaches a part of them.
        let sun: Float = 0.35, noon = SIMD3<Float>(0.82, 0.90, 1) + sun * SIMD3<Float>(1.15, 1.03, 0.86)
        let light = (mix.sky + sun * (mix.morning + mix.noon + mix.evening)) / noon
        // The sky of the night is there for the house from above, where someone has to see it.
        return light * Float((1 - darkness) * (1 - darkness))
    }

    /// The light between two moments changes evenly.
    private struct Moment {
        let minute: Double
        let sky, sun: SIMD3<Float>
        let darkness, redness: Double
    }

    /// Goes by the time of day alone, so today's sunrise and sunset also do for the days around it.
    init(at date: Date, sunrise: Date?, sunset: Date?, outdoors: Outdoors?, calendar: Calendar = .current) {
        func minutes(_ date: Date) -> Double { date.timeIntervalSince(calendar.startOfDay(for: date)) / 60 }
        // In steps, because each new light takes some work to mix.
        let now = (minutes(date) / 3).rounded(.down) * 3
        let rise = sunrise.map(minutes) ?? 7 * 60, set = sunset.map(minutes) ?? 19 * 60
        let moment = Self.moment(at: now, in: Self.moments(rise: rise, set: set))
        clouds = min(max(outdoors?.clouds ?? 0, 0), 1)
        falling = outdoors?.falling
        isFoggy = outdoors?.isFoggy ?? false
        darkness = moment.darkness
        redness = moment.redness * (1 - clouds)

        let isWhite = outdoors?.isWhite ?? false
        isBare = isWhite || !(5...10).contains(calendar.component(.month, from: date))
        // White ground throws a lot of light back.
        let strength: Float = isWhite ? 0.86 : 1
        let sky = Self.sky(moment.sky, under: Float(clouds), falling) * strength
        let sun = moment.sun * pow(1 - Float(clouds), 1.3) * strength
        let height = (now - rise) / max(set - rise, 1)
        let afternoon = Float(Self.ease(height, from: 0.56, to: 0.72)), midday = Float(Self.ease(height, from: 0.26, to: 0.42)) - afternoon
        mix = Mix(sky: sky, morning: sun * (1 - midday - afternoon), noon: sun * midday, evening: sun * afternoon, isWhite: isWhite)
    }

    private static func moments(rise: Double, set: Double) -> [Moment] {
        let night: SIMD3<Float> = [0.375, 0.40, 0.435], blue: SIMD3<Float> = [0.33, 0.36, 0.56], low: SIMD3<Float> = [0.30, 0.28, 0.40]
        let gold: SIMD3<Float> = [0.50, 0.53, 0.70], day: SIMD3<Float> = [0.82, 0.90, 1]
        let red: SIMD3<Float> = [0.55, 0.24, 0.12], golden: SIMD3<Float> = [1.30, 0.80, 0.42], white: SIMD3<Float> = [1.15, 1.03, 0.86]
        return [
            Moment(minute: rise - 75, sky: night, sun: .zero, darkness: 1, redness: 0),
            Moment(minute: rise - 28, sky: blue, sun: .zero, darkness: 0.4, redness: 1),
            Moment(minute: rise, sky: low, sun: red, darkness: 0.12, redness: 1),
            Moment(minute: rise + 40, sky: gold, sun: golden, darkness: 0, redness: 1),
            Moment(minute: rise + 110, sky: day, sun: white, darkness: 0, redness: 0),
            Moment(minute: set - 110, sky: day, sun: white, darkness: 0, redness: 0),
            Moment(minute: set - 50, sky: gold, sun: golden, darkness: 0, redness: 1),
            Moment(minute: set, sky: low, sun: red, darkness: 0.12, redness: 1),
            Moment(minute: set + 28, sky: blue, sun: .zero, darkness: 0.4, redness: 1),
            Moment(minute: set + 75, sky: night, sun: .zero, darkness: 1, redness: 0),
        ]
    }

    private static func moment(at minute: Double, in moments: [Moment]) -> Moment {
        guard let next = moments.firstIndex(where: { $0.minute > minute }) else { return moments[moments.count - 1] }
        guard next > 0 else { return moments[0] }
        let from = moments[next - 1], to = moments[next]
        let share = (minute - from.minute) / (to.minute - from.minute), part = Float(share)
        return Moment(
            minute: minute, sky: from.sky + (to.sky - from.sky) * part, sun: from.sun + (to.sun - from.sun) * part,
            darkness: from.darkness + (to.darkness - from.darkness) * share,
            redness: from.redness + (to.redness - from.redness) * share
        )
    }

    /// Clouds take the color out of the sky, and those that rain or snow take light too.
    private static func sky(_ clear: SIMD3<Float>, under clouds: Float, _ falling: Outdoors.Falling?) -> SIMD3<Float> {
        let gray = (clear.x * 0.3 + clear.y * 0.59 + clear.z * 0.11) * SIMD3<Float>(0.97, 1.01, 1.07)
        let strength: Float = switch falling {
        case .heavyRain: 0.68
        case .rain: 0.8
        case .snow, nil: 0.97
        }
        return clear + (gray * strength - clear) * clouds
    }

    private static func ease(_ x: Double, from start: Double, to end: Double) -> Double {
        let share = min(max((x - start) / (end - start), 0), 1)
        return share * share * (3 - 2 * share)
    }
}

extension House {
    /// The light around it at a moment.
    /// - Parameter sky: the weather from someone who knows it better than Home Assistant.
    func light(at date: Date, under sky: Outdoors? = nil) -> HouseLight {
        HouseLight(at: date, sunrise: sunrise, sunset: sunset, outdoors: sky ?? outdoors)
    }
}
