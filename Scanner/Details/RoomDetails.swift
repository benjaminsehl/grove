import Foundation

/// Everything a person adds about a room besides its scans. Saved as `details.json`.
nonisolated struct RoomDetails: Codable, Equatable, Sendable {
    var things: [Thing] = []
    var measurements: [Measurement] = []
    var note = ""
    /// Folders of things the person removed, so they aren't suggested again.
    var removed: Set<String> = []
    /// Whether the room's own list has replaced the usual parts.
    var hasOwnList: Bool?

    /// Adds what the room is expected to have, keeping everything the person did.
    mutating func suggest(_ wanted: WantedRoom) {
        dropUsual(notIn: wanted)
        for item in wanted.things where !removed.contains(Self.folder(named: item.name)) {
            if let index = things.firstIndex(where: { $0.folder == Self.folder(named: item.name) }) {
                things[index].tip = item.tip
                things[index].shots = item.shots
            } else {
                things.append(Thing(name: item.name, kind: item.kind, folder: Self.folder(named: item.name), tip: item.tip, shots: item.shots))
            }
        }
        if measurements.isEmpty { measurements = wanted.measure.map { Measurement(name: $0) } }
    }

    /// A room that got a list of its own no longer needs the usual parts and lengths, unless the person used them.
    private mutating func dropUsual(notIn wanted: WantedRoom) {
        guard wanted != .anyRoom, hasOwnList != true else { return }
        hasOwnList = true
        let usual = Set(WantedRoom.anyRoom.things.map(\.name)).subtracting(wanted.things.map(\.name))
        things.removeAll { usual.contains($0.name) && $0.isUntouched }
        if measurements.map(\.name) == WantedRoom.anyRoom.measure, measurements.allSatisfy({ $0.length == nil }) { measurements = [] }
    }

    /// Adds a thing the person named, and returns it.
    mutating func add(_ name: String, kind: ThingKind) -> Thing {
        let first = Self.folder(named: name)
        let taken = Set(things.map(\.folder)).union(removed)
        let folder = taken.contains(first)
            ? (2...).lazy.map { "\(first)-\($0)" }.first { !taken.contains($0) } ?? first
            : first
        let thing = Thing(name: name, kind: kind, folder: folder)
        things.append(thing)
        return thing
    }

    mutating func remove(_ thing: Thing) {
        things.removeAll { $0.id == thing.id }
        removed.insert(thing.folder)
    }

    /// The share of the wanted shots that are taken, from 0 to 1.
    var progress: Double {
        let wanted = things.reduce(0) { $0 + $1.wanted.count }
        return wanted == 0 ? 0 : 1 - Double(missingShots) / Double(wanted)
    }

    var missingShots: Int { things.reduce(0) { $0 + $1.missing.count } }

    /// Lowercase letters, digits and dashes, which any program can open.
    static func folder(named name: String) -> String {
        let plain = name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en"))
            .replacing("’", with: "").replacing("'", with: "")
        let words = plain.split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }
        return words.isEmpty ? "thing" : words.joined(separator: "-")
    }
}
