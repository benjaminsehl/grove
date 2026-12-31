/// How long a house takes to warm up, learned from the times it did.
struct WarmUp: Codable, Equatable, Sendable {
    /// One time the heat ran: how far it warmed the house, and how long that took.
    struct Example: Codable, Equatable, Sendable {
        /// When the heat came on, in seconds since 1970.
        let start: Int
        let degrees: Double
        let minutes: Double
    }

    /// The heat never starts longer before a time than this.
    static let longest = 300
    /// Thermostats let the temperature drop this far below the target before they heat, so this is warm enough.
    static let nearEnough = 0.5
    /// A smaller rise says little about the next big one.
    private static let smallestRise = 0.6
    private static let mostExamples = 20
    /// How much the first guess counts, in examples.
    private static let trust = 6.0

    /// Minutes before the radiators make a difference.
    private(set) var delay = 41.0
    /// Minutes for each degree after that. Both start as what was measured in a brick house with radiators.
    private(set) var perDegree = 24.0
    private(set) var examples: [Example] = []

    /// How long before a time the heat has to start, or nil when the house is warm enough already.
    func minutes(from degrees: Double, to target: Double) -> Double? {
        let rise = target - Self.nearEnough - degrees
        return rise > 0 ? min(delay + perDegree * rise, Double(Self.longest)) : nil
    }

    /// The next change of the day, if the heat has to run for it by now. The plan in Home Assistant decides the same way:
    /// see `PlanWarmUp`.
    func change(ahead minute: Int, in day: HeatingPlan.Day, from degrees: Double, askedFor target: Double?) -> HeatingPlan.Change? {
        guard let target, let usual = day.change(at: minute)?.target.warmTo, abs(target - usual) < 0.3,
              let next = day.changes.first(where: { $0.minute > minute }), let wanted = next.target.warmTo, wanted > usual,
              let needed = minutes(from: degrees, to: wanted), Double(next.minute - minute) <= needed
        else { return nil }
        return next
    }

    /// Whether it says something else than an older one, by enough to be worth keeping.
    func differs(from other: WarmUp) -> Bool {
        let rise = 3.0
        let change = delay + perDegree * rise - other.delay - other.perDegree * rise
        let new = examples.filter { !other.examples.contains($0) }
        return abs(change) >= 3 || new.count >= 3
    }

    /// Takes in the times the house warmed up since the last one it knows. Readings are oldest first.
    mutating func learn(from readings: [TemperatureReading]) {
        let last = examples.last?.start ?? 0
        examples = Array((examples + Self.examples(in: readings).filter { $0.start > last }).suffix(Self.mostExamples))
        fit()
    }

    private static func examples(in readings: [TemperatureReading]) -> [Example] {
        var examples: [Example] = []
        var run: [(time: Double, degrees: Double)]?
        /// Whether the heat was seen to be off just before.
        var wasOff = false
        for reading in readings {
            let time = reading.time.timeIntervalSince1970
            guard let degrees = reading.degrees else {
                // Whatever happened in the gap, its length is unknown.
                run = nil
                wasOff = false
                continue
            }
            if reading.isHeating {
                if run == nil, wasOff { run = [] }
                run?.append((time, degrees))
            } else {
                if let run { example(from: run + [(time, degrees)]).map { examples.append($0) } }
                run = nil
            }
            wasOff = !reading.isHeating
        }
        return examples
    }

    private static func example(from run: [(time: Double, degrees: Double)]) -> Example? {
        guard let first = run.first, let last = run.last else { return nil }
        // The temperature creeps at the very end, when the thermostat is about to stop.
        let goal = last.degrees - 0.1
        guard goal - first.degrees >= smallestRise, let there = run.first(where: { $0.degrees >= goal }) else { return nil }
        let minutes = ((there.time - first.time) / 60).rounded()
        return Example(start: Int(first.time), degrees: ((goal - first.degrees) * 10).rounded() / 10, minutes: minutes)
    }

    /// The straight line closest to the examples and to the first guess.
    private mutating func fit() {
        let guess = WarmUp()
        let known = [1.0, 3.0].map { (degrees: $0, minutes: guess.delay + guess.perDegree * $0, weight: Self.trust / 2) }
        let all = known + examples.map { (degrees: $0.degrees, minutes: $0.minutes, weight: 1) }
        let weight = all.reduce(0) { $0 + $1.weight }
        let degrees = all.reduce(0) { $0 + $1.weight * $1.degrees } / weight
        let minutes = all.reduce(0) { $0 + $1.weight * $1.minutes } / weight
        let spread = all.reduce(0) { $0 + $1.weight * ($1.degrees - degrees) * ($1.degrees - degrees) }
        let slope = all.reduce(0) { $0 + $1.weight * ($1.degrees - degrees) * ($1.minutes - minutes) } / spread
        perDegree = min(max(slope, 8), 90).rounded()
        delay = min(max(minutes - perDegree * degrees, 0), 120).rounded()
    }
}
