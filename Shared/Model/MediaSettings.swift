/// What the family set up on the Media page. Home Assistant keeps it, so every phone and iPad has the same.
struct MediaSettings: Codable, Equatable, Sendable {
    var favorites: [Favorite] = []
    /// Only the ones that were changed.
    var scenes: [TheatreScene] = []
    /// Only the ones that were changed. Nil in what was saved before there were spaces.
    var spaces: [MusicSpace]?

    func space(_ kind: MusicSpace.Kind) -> MusicSpace {
        spaces?.first { $0.kind == kind } ?? MusicSpace(kind)
    }

    mutating func save(_ favorite: Favorite) {
        if let index = favorites.firstIndex(where: { $0.id == favorite.id }) {
            favorites[index] = favorite
        } else {
            favorites.append(favorite)
        }
    }

    mutating func save(_ scene: TheatreScene) {
        scenes = scenes.filter { $0.kind != scene.kind } + [scene]
    }

    mutating func save(_ space: MusicSpace) {
        spaces = (spaces ?? []).filter { $0.kind != space.kind } + [space]
    }
}
