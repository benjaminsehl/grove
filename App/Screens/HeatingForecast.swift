import Foundation
import Observation

/// What a heater measured and what it was like outside, and from that how warm the house will be.
@MainActor @Observable
final class HeatingForecast {
    /// Two days tell how warm the walls are.
    private static let memory: TimeInterval = 48 * 3600
    /// Home Assistant keeps details for about this long, for the first time that it learns.
    private static let longMemory: TimeInterval = 10 * 24 * 3600

    /// Nil until they are read.
    private(set) var readings: [TemperatureReading]?
    private(set) var hasFailed = false
    private var outside: OutsideHours?
    private var house: HouseHeat?
    private var hasLookedBack = false

    func load(_ climate: Climate, from store: HouseStore) async {
        let now = Date.now
        let today = Calendar.current.startOfDay(for: now)
        let start = climate.kind == .thermostat ? now - Self.memory : today
        do {
            readings = try await store.temperatures(of: climate.id, since: min(start, today))
            hasFailed = false
        } catch {
            hasFailed = true
            return
        }
        guard climate.kind == .thermostat, let readings else { return }
        // Without a forecast outside, the graph shows only what was measured.
        outside = try? await store.outside(since: start)
        house = outside.flatMap { HouseHeat(after: readings, outside: $0, until: now) }
    }

    /// What the heater would do with a plan. Nil when it isn't following one, or when too little is known.
    func outlook(for plan: HeatingPlan?, of climate: Climate, in house: House?, at now: Date = .now) -> HeatingOutlook? {
        guard let plan, let heat = self.house, let outside, let house, let warmTo = climate.setting?.warmTo,
              climate.schedule?.isRunning == true, climate.setting?.mode != .off, climate.setting?.mode != .cool,
              !climate.isStale(at: now), house.outdoors?.day != .hot, !house.isAway(for: plan)
        else { return nil }
        return HeatingOutlook(
            plan, in: heat, warmTo: warmTo, isHeating: climate.activity == .heating,
            isWarmingUp: climate.schedule?.askingSince != nil,
            outside: outside, weather: house.outdoors?.day, from: now
        )
    }

    /// What the last warm-ups say about how early to start. Nil when that is nothing new.
    func learned(by climate: Climate, from store: HouseStore) async -> WarmUp? {
        guard let known = climate.schedule?.plan?.warmUp, var readings else { return nil }
        if known.examples.isEmpty, !hasLookedBack {
            hasLookedBack = true
            readings = (try? await store.temperatures(of: climate.id, since: .now - Self.longMemory)) ?? readings
        }
        var warmUp = known
        warmUp.learn(from: readings)
        return warmUp.differs(from: known) ? warmUp : nil
    }
}
