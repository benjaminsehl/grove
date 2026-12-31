/// A home to scan, with the names the floor plans use.
nonisolated struct Building: Identifiable, Hashable, Sendable {
    let name: String
    let floors: [Floor]
    let outside: [String]

    var id: String { name }

    /// The floors, then the outside.
    var areas: [Floor] { floors + [Floor(name: Place.outside, rooms: outside)] }

    struct Floor: Identifiable, Hashable, Sendable {
        let name: String
        let rooms: [String]

        var id: String { name }

        /// The room a name stands for. Elsewhere it may be "Basement Landing" or "Bedroom" where the list here says
        /// "Landing" and "Primary Bedroom".
        func room(named name: String) -> String? {
            let wanted = Self.words(name)
            return rooms.first { Self.words($0) == wanted }
                ?? rooms.first { Self.words($0).last == wanted.last && (Self.words($0).count == 1 || wanted.count == 1) }
        }

        private static func words(_ name: String) -> [Substring] {
            name.lowercased().replacing("’", with: "'").split(separator: " ")
        }
    }
}
