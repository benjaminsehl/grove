import Foundation

/// The family's car: how it is, and what can be asked of it. The app never lets it drive.
struct Car: Identifiable, Codable, Equatable, Sendable {
    enum Charging: Codable, Sendable {
        case unplugged, charging, full
        /// Plugged in, but not charging: it waits for its time, or someone stopped it.
        case waiting
        /// Plugged in, but nothing comes out of the plug.
        case noPower
    }

    enum Part: Codable, CaseIterable, Sendable {
        case door, window, trunk, frunk
    }

    /// What can be changed or used from here.
    enum Control: String, Codable, CodingKeyRepresentable, CaseIterable, Sendable {
        case lock, climate, temperature, defrost, charging, limit, trunk, frunk, windows, sentry, lights, horn
    }

    /// What someone should go and do about it.
    enum Trouble: Equatable, Sendable {
        case open([Part])
        case noPower
        case low
    }

    /// Below this it should be plugged in for the night.
    static let lowBattery = 0.3
    /// The coldest and warmest the cabin can be set to.
    static let temperatures = 15.0...28.0
    /// The least and most it can be asked to charge to.
    static let limits = 0.5...1.0

    let id: String
    let name: String
    /// From 0 to 1. Missing until the car has been awake once since Home Assistant started.
    var battery: Double?
    /// In kilometres.
    var range: Double?
    var charging: Charging?
    var fullAt: Date?
    var isLocked: Bool?
    /// The temperature in the cabin.
    var inside: Double?
    var openParts: [Part] = []
    /// Whether it is parked at the house. Where else it could be is never kept.
    var isHome = false
    /// Whether someone is in it.
    var isInUse = false
    /// A car that sleeps doesn't report, so everything else is from before it fell asleep.
    var asleepSince: Date?
    /// How full it charges, from 0 to 1.
    var limit: Double?
    var isClimateOn: Bool?
    /// The temperature the cabin is set to.
    var target: Double?
    var isDefrosting: Bool?
    /// Whether its cameras watch over it.
    var isOnGuard: Bool?
    /// The entity behind each control it has. Missing in a house that was saved before the car had any.
    var controls: [Control: String]?

    /// Being at home doesn't say this, because the car can also stand outside. The cable is in the garage.
    var isInGarage: Bool { isHome && charging.map { $0 != .unplugged } ?? false }

    /// Only at home with nobody in it: doors open and close all day on the road, and there is no plug there.
    var trouble: Trouble? {
        guard isHome, !isInUse else { return nil }
        if !openParts.isEmpty { return .open(openParts) }
        if charging == .noPower { return .noPower }
        if let battery, battery < Self.lowBattery, charging == .unplugged { return .low }
        return nil
    }
}
