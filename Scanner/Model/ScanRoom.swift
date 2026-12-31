import Foundation

/// A room that can be scanned or photographed, found by the name another part of the app uses for it.
public struct ScanRoom: Hashable, Identifiable, Sendable {
    let place: Place
    public var id: Self { self }

    /// Nil when the house has no such room, or when the name fits more than one and the floor doesn't settle it.
    public init?(named name: String, on floor: String?) {
        let floors = Building.home.areas
        let known = floors.filter { floor.map(Self.words)?.first == Self.words($0.name).first }
        let mentioned = floors.filter { Self.words(name).contains(Self.words($0.name)[0]) }
        for group in [known, mentioned, floors] {
            let found = group.compactMap { area in area.room(named: name).map { Place(building: Building.home.name, floor: area.name, room: $0) } }
            if found.count == 1 {
                place = found[0]
                return
            }
        }
        return nil
    }

    private static func words(_ name: String) -> [Substring] { name.lowercased().split(separator: " ") }
}
