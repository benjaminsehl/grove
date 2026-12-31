import Foundation

/// The little that fits on a Watch face or Lock Screen, and when it was true.
struct HouseGlance: Codable, Equatable, Sendable {
    /// The house changes without a widget hearing about it, so old news isn't worth showing.
    static let lifetime: TimeInterval = 60 * 60

    let litRooms: Int
    /// The temperature at the main thermostat.
    let inside: Double?
    /// The door to know about: one that isn't locked, if there is one.
    let door: Door?
    let seen: Date

    init(_ house: House, seen: Date = .now) {
        litRooms = house.rooms.count(where: \.isLit)
        inside = house.climate.first { $0.kind == .thermostat }?.current
        door = house.doors.first { $0.state != .locked } ?? house.doors.first
        self.seen = seen
    }

    var expires: Date { seen + Self.lifetime }
}
